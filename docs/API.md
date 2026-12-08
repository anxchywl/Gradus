# Gradus API Contract

The boundary between the Flutter repository interfaces and the backend service.
Product meaning stays in [PRODUCT.md](./PRODUCT.md); this document owns endpoint
and wire-shape decisions.

## Current implementation

Gradus serves syllabus extraction and health checks. The host provides the
feature's transcript repository.

| Endpoint | Authentication | Purpose |
|---|---|---|
| `POST /api/v1/syllabus-extractions` | Bearer | Read a syllabus PDF or Word document into a course draft |
| `GET /health/live` | No | Process liveness |
| `GET /health/ready` | No | Service readiness; the service has no dependency to wait on |

### Syllabus extraction

`POST /api/v1/syllabus-extractions` takes the document as the request body -
one file, so there is no form parser in the path - and requires an
`Idempotency-Key`, because the call costs money and a retry must be recognisable
  as one. Completed drafts are cached in memory by account and key. A retry can
  reuse a cached draft while it is still present in the same process.

`Content-Type` is `application/pdf` or
`application/vnd.openxmlformats-officedocument.wordprocessingml.document`, but
the header is a claim: the type is decided by the leading bytes, `%PDF-` or a
zip header, and a mismatch between the two is resolved in favour of the bytes.

```json
{"data": {"code": "MATH 273", "title": "Linear Algebra with Applications",
          "credits": 8, "creditUnit": "ECTS", "term": "Fall 2026",
          "assessments": [{"name": "Midterm exam", "weight": 40}]},
 "meta": {"request_id": "..."}}
```

Course fields in `data` are nullable, and `assessments` is a list that may be
empty. Each assessment has a name and weight. Weights are percentages
of the final grade and are reported as extracted, never scaled to total 100.
Credits carry the unit as printed and are never converted between credit
systems.

| Code | Status | Means |
|---|---|---|
| `document_unsupported_type` | 422 | The bytes are neither a PDF nor a Word document |
| `document_empty` | 422 | Nothing was uploaded |
| `document_unreadable` | 422 | The parser cannot read the file, or the Word archive exceeds 20 MiB expanded or 200:1 compression for any member |
| `document_encrypted` | 422 | Password protected |
| `document_has_no_text` | 422 | Nothing to read; a scanned PDF, and there is no OCR |
| `document_too_large` | 413 | Larger than `SYLLABUS_DOCUMENT_MAX_BYTES` |
| `idempotency_key_invalid` | 422 | Header missing or malformed |
| `service_busy` | 429 | Every place for an upload or for reading one is taken; `Retry-After` says when to try again |
| `request_timeout` | 408 | The body did not arrive within `REQUEST_BODY_TIMEOUT_SECONDS` |
| `rate_limited` | 429 | The short-window per-account rate limit is exhausted |
| `daily_limit` | 429 | The per-account daily extraction cap is exhausted |
| `daily_budget_exhausted` | 429 | The shared daily extraction budget is exhausted |
| `extraction_unavailable` | 503 | No API key configured, or the model call failed |

## Conventions every endpoint follows

- **Versioning.** Every non-health endpoint is prefixed `/api/v1`. The prefix is
  there from the first endpoint so a breaking change never needs a shim.
- **Success shape.** `{"data": ..., "meta": {"request_id": "..."}}`.
- **Error shape.** `{"error": {"code": "...", "message": "...", "request_id": "...", "details": ...}}`.
  `details` is optional. Clients switch on the stable `code` and display
  their own localized text.
- **Correlation.** Every response carries `X-Request-ID`. A client may supply one;
  it is used only when it matches `^[A-Za-z0-9._-]{1,64}$`, and is otherwise
  replaced.
- **Authentication.** `Authorization: Bearer <token>`. The token is resolved to
  an identity by the configured adapter. In production, send a Firebase ID token
  for a verified `@nu.edu.kz` email. The token of a syllabus
  upload is verified before the service reads the body. Identity, role and ownership
  come from the resolved credential.

  | Code | Status | Means |
  |---|---|---|
  | `token_missing` | 401 | Missing or malformed bearer header |
  | `token_invalid` | 401 | The adapter does not accept the token |
  | `campus_account_required` | 403 | The Firebase token is valid, but lacks a verified `@nu.edu.kz` email |
  | `host_auth_unconfigured` | 401 | The non-production `host` adapter has no issuer or key |
  | `auth_keys_unavailable` | 503 | The Firebase verification keys could not be fetched; the token was not judged |
- **Caching.** Every `/api/` response is `Cache-Control: private, no-store`.

## Conventions for endpoints not yet written

These are decided in advance so the first one does not set a precedent by
accident.

- **Mutations with an external or duplicated effect** require an
  `Idempotency-Key` header matching `^[A-Za-z0-9._:-]{16,128}$`. Parsing is in
  `backend/app/api/headers.py` and tested. Durable storage and request locking
  are not built.
- **Editable resources** carry a version as `ETag` and require `If-Match` on
  write. A mismatch is `409` and the client reloads before retrying.
- **Lists** paginate by opaque cursor. The client never constructs one.
- **Status codes.** `401` unauthenticated, `403` authenticated but not
  permitted, `404` absent or deliberately invisible, `409` conflict, `413` body
  too large, `422` validation, `429` rate limited, `503` a dependency is down.

## Repository mapping

The remote implementation of `SyllabusImporter` is the only Flutter
repository in `gradus_feature/lib/src/domain/repositories.dart` that calls
the Gradus API.

| Flutter interface | Endpoint | Request | Response | Errors |
|---|---|---|---|---|
| `SyllabusImporter.importFromFile` | `POST /api/v1/syllabus-extractions` | PDF or DOCX body | draft | the table above |
| `TranscriptRepository.load` | No Gradus endpoint | - | - | - |
| `TranscriptRepository.save` | No Gradus endpoint | - | - | - |
| `GradeScaleRepository.active` | No Gradus endpoint | - | - | - |
