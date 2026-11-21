from __future__ import annotations

import re

from app.domain.errors import UnauthorizedError, ValidationError

BEARER_TOKEN_PATTERN = re.compile(
    r"Bearer +([A-Za-z0-9._~+/-]+=*)[ \t]*", re.IGNORECASE | re.ASCII
)
IDEMPOTENCY_KEY_PATTERN = re.compile(r"^[A-Za-z0-9._:-]{16,128}$")
ETAG_PATTERN = re.compile(r'^"?(\d+)"?$')


def require_bearer_token(value: str | None) -> str:
    match = BEARER_TOKEN_PATTERN.fullmatch(value or "")
    if match is None:
        raise UnauthorizedError("token_missing", "Authentication is required.")
    return match.group(1)


def require_idempotency_key(value: str | None) -> str:
    if value is None or IDEMPOTENCY_KEY_PATTERN.fullmatch(value) is None:
        raise ValidationError(
            "idempotency_key_invalid",
            "A valid Idempotency-Key header is required.",
        )
    return value


def require_expected_version(value: str | None) -> int:
    match = ETAG_PATTERN.fullmatch(value or "")
    if match is None or int(match.group(1)) < 1:
        raise ValidationError(
            "expected_version_invalid",
            "A valid If-Match version is required.",
        )
    return int(match.group(1))
