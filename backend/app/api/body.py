from __future__ import annotations

import asyncio

from fastapi import Request

from app.config import Settings
from app.domain.errors import RequestTimeoutError, RequestTooLargeError


def _too_large() -> RequestTooLargeError:
    return RequestTooLargeError(message="The request body is too large.")


async def receive_body(request: Request, settings: Settings) -> None:
    limit = settings.body_limit_for(request.url.path)
    declared = request.headers.get("Content-Length")
    if declared is not None and declared.isdigit() and int(declared) > limit:
        raise _too_large()

    # a declared Content-Length can lie, so count what actually arrives
    chunks: list[bytes] = []
    received = 0
    try:
        async with asyncio.timeout(settings.request_body_timeout_seconds):
            async for chunk in request.stream():
                received += len(chunk)
                if received > limit:
                    raise _too_large()
                chunks.append(chunk)
    except TimeoutError as error:
        raise RequestTimeoutError(
            message="The request body took too long to arrive.",
            # the rest of the body may never come, so the connection ends too
            headers={"Connection": "close"},
        ) from error
    request._body = b"".join(chunks)  # noqa: SLF001
