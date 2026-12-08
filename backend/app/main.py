from __future__ import annotations

import re
from collections.abc import AsyncIterator, Awaitable, Callable
from contextlib import asynccontextmanager
from uuid import uuid4

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from numer_identity import KeySource
from starlette.exceptions import HTTPException as StarletteHttpException
from starlette.responses import Response

from app.api.body import receive_body
from app.api.errors import (
    handle_app_error,
    handle_http_error,
    handle_unexpected_error,
    handle_validation_error,
)
from app.api.router import router
from app.config import (
    SYLLABUS_EXTRACTION_PATH,
    AppEnvironment,
    AuthAdapter,
    Settings,
    get_settings,
)
from app.dependencies import require_identity
from app.domain.errors import AppError
from app.infrastructure.auth import (
    create_firebase_resolver,
    create_principal_resolver,
)
from app.infrastructure.guards import UploadSlots
from app.infrastructure.syllabus import create_syllabus_service

REQUEST_ID_PATTERN = re.compile(r"^[A-Za-z0-9._-]{1,64}$")
BODY_METHODS = {"POST", "PUT", "PATCH", "DELETE"}


def create_app(
    settings: Settings | None = None,
    *,
    firebase_key_source: KeySource | None = None,
) -> FastAPI:
    active_settings = settings or get_settings()

    @asynccontextmanager
    async def lifespan(application: FastAPI) -> AsyncIterator[None]:
        close_identity = None
        if active_settings.auth_adapter == AuthAdapter.firebase:
            resolver, close_identity = create_firebase_resolver(
                active_settings,
                firebase_key_source,
            )
        else:
            resolver = create_principal_resolver(active_settings)
        application.state.principal_resolver = resolver
        service, aclose = create_syllabus_service(active_settings)
        application.state.syllabus_service = service
        yield
        if aclose is not None:
            await aclose()
        if close_identity is not None:
            await close_identity()

    application = FastAPI(
        title="Gradus API",
        version="0.1.0",
        docs_url="/documentation" if active_settings.api_docs_enabled else None,
        redoc_url=None,
        openapi_url="/openapi.json" if active_settings.api_docs_enabled else None,
        lifespan=lifespan,
    )
    application.state.settings = active_settings
    uploads = UploadSlots(active_settings.syllabus_concurrent_uploads)
    application.add_middleware(
        CORSMiddleware,
        allow_origins=active_settings.cors_allowed_origins,
        # bearer tokens, so no cookie ever needs to cross an origin
        allow_credentials=False,
        allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=[
            "Authorization",
            "Content-Type",
            "Idempotency-Key",
            "If-Match",
            "X-Request-ID",
        ],
        expose_headers=["ETag", "Idempotent-Replayed", "Retry-After", "X-Request-ID"],
    )

    @application.middleware("http")
    async def request_context(
        request: Request,
        call_next: Callable[[Request], Awaitable[Response]],
    ) -> Response:
        supplied = request.headers.get("X-Request-ID", "")
        request_id = (
            supplied if REQUEST_ID_PATTERN.fullmatch(supplied) else str(uuid4())
        )
        request.state.request_id = request_id

        path = request.url.path
        try:
            if request.method == "POST" and path == SYLLABUS_EXTRACTION_PATH:
                # a stranger's upload must cost nothing, so the token comes first
                await require_identity(request, request.headers.get("Authorization"))
                with uploads.hold():
                    await receive_body(request, active_settings)
                    response = await call_next(request)
            else:
                if request.method in BODY_METHODS:
                    await receive_body(request, active_settings)
                response = await call_next(request)
        except AppError as error:
            response = await handle_app_error(request, error)
        response.headers["X-Request-ID"] = request_id
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["Referrer-Policy"] = "no-referrer"
        if path.startswith("/api/"):
            response.headers["Cache-Control"] = "private, no-store"
        if active_settings.environment == AppEnvironment.production:
            response.headers["Strict-Transport-Security"] = (
                "max-age=31536000; includeSubDomains"
            )
        return response

    application.add_exception_handler(AppError, handle_app_error)  # type: ignore[arg-type]
    application.add_exception_handler(
        RequestValidationError,
        handle_validation_error,  # type: ignore[arg-type]
    )
    application.add_exception_handler(
        StarletteHttpException,
        handle_http_error,  # type: ignore[arg-type]
    )
    application.add_exception_handler(Exception, handle_unexpected_error)
    application.include_router(router)
    return application
