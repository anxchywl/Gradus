from __future__ import annotations

from collections.abc import AsyncIterator

import pytest
from fastapi import APIRouter
from fastapi.testclient import TestClient
from httpx import ASGITransport, AsyncClient

from app.config import SYLLABUS_EXTRACTION_PATH, AppEnvironment, AuthAdapter
from app.domain.errors import NotFoundError
from app.main import create_app
from tests.conftest import settings

probe = APIRouter()


@probe.get("/api/v1/boom")
async def _boom() -> None:
    raise RuntimeError("an internal detail that must not escape")


@probe.get("/api/v1/missing")
async def _missing() -> None:
    raise NotFoundError("thing_not_found", "No such thing.")


@probe.post("/api/v1/echo")
async def _echo() -> dict[str, str]:
    return {"status": "ok"}


@pytest.fixture
def client() -> TestClient:
    application = create_app(settings(REQUEST_BODY_MAX_BYTES=1024))
    application.include_router(probe)
    return TestClient(application, raise_server_exceptions=False)


def test_documentation_is_off_by_default(client: TestClient) -> None:
    assert client.get("/documentation").status_code == 404
    assert client.get("/openapi.json").status_code == 404


def test_liveness_reports_a_request_id(client: TestClient) -> None:
    response = client.get("/health/live")
    assert response.status_code == 200
    assert response.json()["data"]["status"] == "ok"
    assert response.headers["X-Request-ID"]


def test_security_headers_are_present(client: TestClient) -> None:
    headers = client.get("/health/live").headers
    assert headers["X-Content-Type-Options"] == "nosniff"
    assert headers["Referrer-Policy"] == "no-referrer"


def test_api_responses_are_not_cached(client: TestClient) -> None:
    response = client.get("/api/v1/missing")
    assert response.headers["Cache-Control"] == "private, no-store"


def test_hsts_only_in_production(client: TestClient) -> None:
    assert "Strict-Transport-Security" not in client.get("/health/live").headers
    production = TestClient(
        create_app(
            settings(
                APP_ENV=AppEnvironment.production,
                AUTH_ADAPTER=AuthAdapter.firebase,
                FIREBASE_PROJECT_ID="gradus-test",
            )
        ),
        raise_server_exceptions=False,
    )
    assert "Strict-Transport-Security" in production.get("/health/live").headers


def test_a_supplied_request_id_is_echoed_when_it_is_well_formed(
    client: TestClient,
) -> None:
    response = client.get("/health/live", headers={"X-Request-ID": "abc-123"})
    assert response.headers["X-Request-ID"] == "abc-123"


def test_a_hostile_request_id_is_replaced(client: TestClient) -> None:
    hostile = "line\nbreak and spaces"
    response = client.get("/health/live", headers={"X-Request-ID": hostile})
    assert response.headers["X-Request-ID"] != hostile


def test_domain_errors_use_the_envelope(client: TestClient) -> None:
    response = client.get("/api/v1/missing")
    assert response.status_code == 404
    error = response.json()["error"]
    assert error["code"] == "thing_not_found"
    assert error["request_id"]


def test_an_unexpected_error_leaks_nothing(client: TestClient) -> None:
    response = client.get("/api/v1/boom")
    assert response.status_code == 500
    body = response.text
    assert "an internal detail" not in body
    assert "RuntimeError" not in body
    assert "Traceback" not in body
    assert response.json()["error"]["code"] == "internal_error"


def test_an_oversized_body_is_refused(client: TestClient) -> None:
    response = client.post("/api/v1/echo", content=b"x" * 2048)
    assert response.status_code == 413
    assert response.json()["error"]["code"] == "request_body_too_large"


def test_an_understated_content_length_does_not_bypass_the_cap(
    client: TestClient,
) -> None:
    # the declared length is a lie; the streamed count is what must decide
    response = client.post(
        "/api/v1/echo",
        content=b"x" * 2048,
        headers={"Content-Length": "10"},
    )
    assert response.status_code in {400, 413}


@pytest.mark.parametrize(
    "authorization", [None, "Basic token", "Bearer", "Bearer ", "Bearer two tokens"]
)
async def test_uploads_without_a_bearer_token_do_not_read_the_body(
    authorization: str | None,
) -> None:
    body_read = False

    async def document() -> AsyncIterator[bytes]:
        nonlocal body_read
        body_read = True
        yield b"an upload body"

    transport = ASGITransport(app=create_app(settings()), raise_app_exceptions=False)
    headers = {} if authorization is None else {"Authorization": authorization}
    async with AsyncClient(transport=transport) as client:
        response = await client.post(
            f"http://testserver{SYLLABUS_EXTRACTION_PATH}",
            headers=headers,
            content=document(),
        )

    assert not body_read
    assert response.status_code == 401
    assert response.json()["error"]["code"] == "token_missing"
    assert response.headers["Cache-Control"] == "private, no-store"
