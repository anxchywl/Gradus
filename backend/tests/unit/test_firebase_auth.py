from __future__ import annotations

import time
from typing import Any

import pytest
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.rsa import RSAPublicKey
from fastapi.testclient import TestClient
from numer_identity import KeysUnavailable
from numer_identity.testing import (
    StaticKeySource,
    hs256_token,
    make_test_keypair,
    sign_token,
    unsigned_token,
    valid_claims,
)

from app.config import AuthAdapter, Settings
from app.dependencies import CurrentIdentity
from app.domain.auth import AccountStatus, TokenIdentityResolver
from app.domain.errors import ForbiddenError, ServiceUnavailableError, UnauthorizedError
from app.infrastructure.auth import (
    create_firebase_resolver,
    create_principal_resolver,
)
from app.main import create_app
from tests.conftest import settings

PROJECT_ID = "gradus-test"
ISSUER = f"https://securetoken.google.com/{PROJECT_ID}"
UID = "firebase-uid-1"

# one key pair for the whole module, generating rsa material is not free
_private_key, _public_key = make_test_keypair()
_foreign_key, _ = make_test_keypair()


class UnreachableKeySource:
    async def get(self, kid: str) -> RSAPublicKey | None:
        raise KeysUnavailable("no usable firebase public keys")


def _settings() -> Settings:
    return settings(
        AUTH_ADAPTER=AuthAdapter.firebase,
        FIREBASE_PROJECT_ID=PROJECT_ID,
    )


def _resolver() -> TokenIdentityResolver:
    resolver, _ = create_firebase_resolver(
        _settings(),
        StaticKeySource({"test": _public_key}),
    )
    return resolver


def _claims(**overrides: Any) -> dict[str, Any]:
    return valid_claims(PROJECT_ID, UID, time.time(), **overrides)


def _token(**overrides: Any) -> str:
    return sign_token(_claims(**overrides), _private_key)


async def test_a_valid_token_resolves_to_the_firebase_account() -> None:
    identity = await _resolver().resolve(_token(email="student@NU.EDU.KZ"))

    assert identity.external_subject == UID
    assert identity.external_issuer == ISSUER
    assert identity.account_status is AccountStatus.active
    assert identity.display_name == "Test User"
    assert identity.is_operator is False


@pytest.mark.parametrize(
    "claims",
    [
        pytest.param({"email": None}, id="missing email"),
        pytest.param({"email": "@nu.edu.kz"}, id="empty local part"),
        pytest.param({"email": "student@example.com"}, id="non-campus email"),
        pytest.param({"email": "student@othernu.edu.kz"}, id="different domain"),
        pytest.param({"email_verified": False}, id="unverified email"),
        pytest.param({"email_verified": "true"}, id="non-boolean verification"),
        pytest.param(
            {"email": "student@example.com", "numer_roles": ["gradus:operator"]},
            id="non-campus operator",
        ),
    ],
)
async def test_a_verified_university_email_is_required(claims: dict[str, Any]) -> None:
    with pytest.raises(ForbiddenError) as raised:
        await _resolver().resolve(_token(**claims))

    assert raised.value.status_code == 403
    assert raised.value.code == "campus_account_required"


@pytest.mark.parametrize(
    "claims",
    [
        pytest.param({"aud": "another-project"}, id="wrong audience"),
        pytest.param(
            {"iss": "https://securetoken.google.com/another-project"},
            id="wrong issuer",
        ),
        pytest.param({"exp": int(time.time()) - 600}, id="expired"),
    ],
)
async def test_a_token_that_cannot_be_trusted_is_refused(
    claims: dict[str, Any],
) -> None:
    with pytest.raises(UnauthorizedError):
        await _resolver().resolve(_token(**claims))


@pytest.mark.parametrize(
    "token",
    [
        pytest.param(
            hs256_token(
                _claims(),
                _public_key.public_bytes(
                    encoding=serialization.Encoding.PEM,
                    format=serialization.PublicFormat.SubjectPublicKeyInfo,
                ),
            ),
            id="hs256 signed with the public key",
        ),
        pytest.param(unsigned_token(_claims()), id="unsigned"),
        pytest.param(sign_token(_claims(), _foreign_key), id="foreign signature"),
        pytest.param(
            sign_token(_claims(), _private_key, kid="unknown"),
            id="unknown kid",
        ),
        pytest.param("not-a-token", id="malformed"),
        pytest.param("", id="empty"),
    ],
)
async def test_a_forged_token_is_refused(token: str) -> None:
    with pytest.raises(UnauthorizedError):
        await _resolver().resolve(token)


async def test_unavailable_keys_are_an_outage_rather_than_a_verdict() -> None:
    resolver, _ = create_firebase_resolver(_settings(), UnreachableKeySource())

    with pytest.raises(ServiceUnavailableError) as raised:
        await resolver.resolve(_token())

    assert raised.value.status_code == 503
    assert raised.value.code == "auth_keys_unavailable"


async def test_the_operator_role_comes_from_the_roles_claim() -> None:
    identity = await _resolver().resolve(
        _token(numer_roles=["clavis:operator", "gradus:operator"])
    )

    assert identity.is_operator is True


@pytest.mark.parametrize(
    "claims",
    [
        pytest.param({"roles": ["gradus:operator"]}, id="a different claim"),
        pytest.param({"numer_roles": "gradus:operator"}, id="not a list"),
        pytest.param({"numer_roles": {"gradus:operator": True}}, id="a mapping"),
        pytest.param({"numer_roles": ["gradus:operatorr"]}, id="a near miss"),
    ],
)
async def test_nothing_else_grants_the_operator_role(claims: dict[str, Any]) -> None:
    identity = await _resolver().resolve(_token(**claims))

    assert identity.is_operator is False


def test_the_synchronous_factory_refuses_the_firebase_adapter() -> None:
    with pytest.raises(ValueError, match="create_firebase_resolver"):
        create_principal_resolver(_settings())


async def test_the_default_key_source_is_built_and_closed_without_a_fetch() -> None:
    _, aclose = create_firebase_resolver(_settings())

    await aclose()


def test_a_route_authenticates_a_firebase_bearer_token() -> None:
    application = create_app(
        _settings(),
        firebase_key_source=StaticKeySource({"test": _public_key}),
    )

    @application.get("/identity-probe")
    async def probe(identity: CurrentIdentity) -> dict[str, str]:
        return {"subject": identity.external_subject}

    with TestClient(application) as client:
        accepted = client.get(
            "/identity-probe",
            headers={"Authorization": f"Bearer {_token()}"},
        )
        refused = client.get(
            "/identity-probe",
            headers={"Authorization": f"Bearer {_token(aud='another-project')}"},
        )
        forbidden = client.get(
            "/identity-probe",
            headers={"Authorization": f"Bearer {_token(email_verified=False)}"},
        )

    assert accepted.status_code == 200
    assert accepted.json() == {"subject": UID}
    assert refused.status_code == 401
    assert refused.json()["error"]["code"] == "token_invalid"
    assert forbidden.status_code == 403
    assert forbidden.json()["error"]["code"] == "campus_account_required"


def test_the_service_starts_without_fetching_keys() -> None:
    # the default source reaches the network only when a token has to be verified
    with TestClient(create_app(_settings())) as client:
        assert client.get("/health/ready").status_code == 200
