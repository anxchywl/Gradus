from __future__ import annotations

import asyncio
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager
from pathlib import Path

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient, Response

from app.config import SYLLABUS_EXTRACTION_PATH, AuthAdapter
from app.main import create_app
from tests.conftest import settings

ROOT = Path(__file__).parents[3]
STUDENT = {
    "Authorization": "Bearer student-token-value",
    "Idempotency-Key": "an-idempotency-key-0001",
}


@asynccontextmanager
async def _client(**overrides: object) -> AsyncIterator[AsyncClient]:
    application: FastAPI = create_app(
        settings(
            AUTH_ADAPTER=AuthAdapter.development,
            DEVELOPMENT_AUTH_TOKEN="student-token-value",
            DEVELOPMENT_OPERATOR_AUTH_TOKEN="operator-token-value",
            SYLLABUS_API_KEY="test-key",
            **overrides,
        )
    )
    transport = ASGITransport(app=application, raise_app_exceptions=False)
    async with (
        application.router.lifespan_context(application),
        AsyncClient(transport=transport, base_url="http://testserver") as client,
    ):
        yield client


async def _post(client: AsyncClient, document: AsyncIterator[bytes]) -> Response:
    return await client.post(
        SYLLABUS_EXTRACTION_PATH, headers=STUDENT, content=document
    )


@pytest.mark.parametrize(
    ("authorization", "code"),
    [
        (None, "token_missing"),
        ("Basic token", "token_missing"),
        ("Bearer", "token_missing"),
        ("Bearer ", "token_missing"),
        ("Bearer two tokens", "token_missing"),
        ("Bearer a-token-nobody-issued", "token_invalid"),
    ],
)
async def test_an_upload_without_a_valid_token_is_never_read(
    authorization: str | None, code: str
) -> None:
    body_read = False

    async def document() -> AsyncIterator[bytes]:
        nonlocal body_read
        body_read = True
        yield b"an upload body"

    headers = {} if authorization is None else {"Authorization": authorization}
    async with _client() as client:
        response = await client.post(
            SYLLABUS_EXTRACTION_PATH, headers=headers, content=document()
        )

    assert not body_read
    assert response.status_code == 401
    assert response.json()["error"]["code"] == code
    assert response.headers["Cache-Control"] == "private, no-store"


async def test_an_upload_past_the_places_is_told_to_try_again() -> None:
    arriving = asyncio.Event()
    finish = asyncio.Event()

    async def unfinished() -> AsyncIterator[bytes]:
        arriving.set()
        yield b"half "
        await finish.wait()
        yield b"a document"

    async def whole() -> AsyncIterator[bytes]:
        yield b"a document"

    async with _client(SYLLABUS_CONCURRENT_UPLOADS=1) as client:
        first = asyncio.create_task(_post(client, unfinished()))
        await arriving.wait()
        refused = await _post(client, whole())
        assert (await client.get("/health/ready")).status_code == 200
        finish.set()
        await first
        after = await _post(client, whole())

    assert refused.status_code == 429
    assert refused.json()["error"]["code"] == "service_busy"
    assert refused.headers["Retry-After"]
    # the place is free again, and the refusal is about the document this time
    assert after.json()["error"]["code"] == "document_unsupported_type"


async def test_a_body_that_never_ends_is_given_up_and_frees_its_place() -> None:
    async def stalled() -> AsyncIterator[bytes]:
        yield b"half a document"
        await asyncio.sleep(60)

    async with _client(
        SYLLABUS_CONCURRENT_UPLOADS=1, REQUEST_BODY_TIMEOUT_SECONDS=0.05
    ) as client:
        for _ in range(2):
            response = await _post(client, stalled())
            assert response.status_code == 408
            assert response.json()["error"]["code"] == "request_timeout"
            assert response.headers["Connection"] == "close"


def test_uvicorn_caps_connections_wherever_it_is_started() -> None:
    dockerfile = (ROOT / "backend" / "Dockerfile").read_text()
    compose = (ROOT / "docker" / "docker-compose.production.yml").read_text()
    assert '"--limit-concurrency", "64"' in dockerfile
    assert '- --limit-concurrency\n      - "64"' in compose
