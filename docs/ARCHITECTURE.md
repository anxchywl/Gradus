# Gradus Architecture

How this is put together, why, and what the client can and cannot be trusted to
enforce.

## Where everything is written down

Each document owns its subject once. Nothing is repeated between them, so a fact
that changes has exactly one place to change.

| File | Owns |
|---|---|
| [../README.md](../README.md) | What this is, how to run it, and the limits worth knowing first |
| [PRODUCT.md](./PRODUCT.md) | Product behaviour and rules; what is undecided |
| This file | Package split, layers, host contract, state, account isolation, localization, security boundaries, the control inventory, known limitations, threat model, test strategy |
| [API.md](./API.md) | Implemented endpoints, wire shapes, error codes, versioning |
| [INFRASTRUCTURE.md](./INFRASTRUCTURE.md) | Toolchain, running, checks, secrets, builds, environments, CI, deployment, recovery |
| [../AGENTS.md](../AGENTS.md) | Coding rules |

## Flutter packages

The one-way chain `gradus_app -> gradus_feature -> numer_ui` is enforced by each
package's pubspec rather than by convention: `numer_ui` cannot reach the feature
because it does not depend on it, and there is no arrangement of imports that
would let it.

`numer_ui` is NUmer's design language: tokens, components and a `packages/numer_ui/lib/compat.dart`
layer that keeps the widget names this feature was written against. It lives in
the NUmer repository at `packages/numer_ui` and both packages here depend on it
by git tag, so a change to it is made there and adopted by moving the tag.
Nothing about GPA belongs in it. The colours come from the host's theme, which
must be built with `NumerTheme.build`; the standalone host does that with an
indigo seed.

`gradus_app` is scaffolding. It exists so the feature can be run without a host and
is not what ships. A release build needs both development access flags and a
development token to open.

## Layers

`gradus_feature/lib/src` and `backend/app` are each split, and a test in
`gradus_feature/test/boundaries` and `backend/tests/boundaries` fails the build if
the split is crossed.

| Layer | Holds | May not |
|---|---|---|
| `domain/` | Entities, value objects, validation, repository interfaces | Import Flutter, a web framework, an ORM, http or storage |
| `application/` | Controllers, use cases, account isolation | Depend on a concrete implementation |
| `data/` / `infrastructure/` | Repository implementations, persistence, auth resolvers | - |
| `presentation/` / `api/` | Screens, widgets, routers, formatting | Reach past their neighbour |

Client dependencies are assembled through the factories in
`gradus_feature/lib/src/config/gradus_scope.dart`. `GradusFeature` exposes the
controller through `GradusScope`. The backend wires through `create_app` and
`backend/app/dependencies.py`.

## Mounting inside a host

NUmer opens GPA as a pushed route with its own scaffold. It supplies a
transcript repository backed by its Hive records. The example below uses the
feature's preference-backed repository for a standalone host.

```dart
GradusFeature(
  session: GradusSession(
    idToken: idToken,
    accountId: id,
    onSessionExpired: onSessionExpired,
  ),
  dependencies: createLocalDependencies(
    accountId: id,
    syllabus: createSyllabusImporter(
      baseUri: apiBase,
      idToken: idToken,
      onSessionExpired: onSessionExpired,
    ),
  ),
  config: GradusConfig.remote(baseUri: apiBase),
  // the host already has an app bar and a surface; a second set nests
  chrome: GradusChrome.host,
)
```

`GradusChrome.own` is the default and is what the standalone host runs: the
feature supplies its own `Scaffold` and names itself in an app bar.
`GradusChrome.host` drops both and returns the scrollable alone, which NUmer
mounts inside `NumerModuleScaffold`. A pushed course detail keeps its own chrome
in either mode.

Whatever the chrome, the host theme comes from `NumerTheme.build`; the feature
fails to build under any other.

The host supplies a `Material` ancestor through its scaffold. Gradus form sheets
open on the root navigator and handle their own keyboard insets.

Syllabus import exists only when an importer is passed in; a remote config does
not create one. `createSampleDependencies()` with `GradusConfig.sample()` runs
the feature with nothing leaving the device.

**A host that cannot issue a token passes no importer.** Extraction costs money
per call, and every control on it - the per-account allowance and the
idempotency store alike - is keyed on the subject the credential resolves to, so
an endpoint reached without one has no allowance to enforce rather than a
generous one. The alternatives were weighed and refused: a shared token compiled
into the client is recoverable from the binary and is rejected by
`backend/tests/unit/test_ci_policy.py`. NUmer only supplies an importer when
Gradus has a configured base URL. `canImportSyllabus` hides the import control
when there is no importer.

### Backend identity

The only production adapter is `firebase`. NUmer signs students in
with Firebase and supplies ID tokens through a provider. The backend verifies
it with the shared `numer_identity` library, pinned by git tag: an RS256
signature by one of Google's published keys, the issuer and audience of
`FIREBASE_PROJECT_ID` and the timestamps. The resolver then requires a verified
`@nu.edu.kz` email before it resolves an identity or grants operator access.
Anonymous, custom and tenant sign-ins are refused. Firebase verification uses
public keys and requires no Firebase service credential or private signing key.

| Setting | Value |
|---|---|
| `AUTH_ADAPTER` | `firebase`, explicitly set |
| `FIREBASE_PROJECT_ID` | required, with no default in code |
| `FIREBASE_ROLES_CLAIM` | `numer_roles`, the default; a list of strings |
| `FIREBASE_OPERATOR_ROLE` | `gradus:operator`, the default |

The subject is the Firebase uid. It is also the rate-limit key, so it has to be
the same id the host passes as `accountId`. If the two disagree, one student's
device storage and their server allowance are being kept under two different
names. Nothing about the account is stored.

Google's keys are fetched when a token first needs them, never at startup, and
cached. With no usable key the answer is `503`, not `401`: an outage says nothing
about the token, so a host must not sign the student out over it.

The deprecated `host` adapter is available in non-production environments. It
verifies a JWT against a configured issuer and key (`HOST_JWT_*`) and verifies
the audience when `HOST_JWT_AUDIENCE` is set.

Remote configuration requires HTTPS. The standalone debug host is the only
caller that may opt into plain HTTP, and only to a backend on the same machine.

| Concern | Owner |
|---|---|
| Authentication, token issue and refresh | Host |
| Who the student is, and what their credential may do | Host, or whatever resolves its session |
| Theme, locale, lifecycle, top-level navigation | Host |
| The app bar and the surface behind the feature | Host under `GradusChrome.host`, the feature under `GradusChrome.own` |
| Which data source the feature runs on | Host, by what it passes in |
| GPA navigation, screens and state | Feature |
| GPA strings, in three languages | Feature |

The feature never creates a `MaterialApp`, never reads a locale of its own,
never persists a token, and never asks anyone to sign in.

The host supplies a token provider, not a token. `idToken` is asked before every
request and its answer is not kept; it returns any string the backend can
exchange for an identity. On a `401` the feature calls `onSessionExpired` once:
`true` repeats the same request once with a new token and the same idempotency
key, while `false` or a second `401` ends in the ordinary failure. The feature
does not parse a token, does not refresh it itself, and does not decide what it
is allowed to do. **There is no role in this contract.** The standalone host can
hold a student or an operator development session, and the difference is which
token it sends; the backend decides what that token means.

A host may bring its own storage: `TranscriptRepository`,
`GradeScaleRepository` and `StaticGradeScaleRepository` are exported for a
`GradusDependencies` built outside the package.

## State

Flutter's own primitives only: `ChangeNotifier`, `AnimatedBuilder`, `setState`.
No state-management package.

The controller is owned by `GradusFeature`, which creates one per account and
disposes it when the account changes; `GradusScope` is the `InheritedWidget` that
exposes it, not the thing that builds it. That split matters: a scope that built
its own controller would hand out a fresh, empty one every time anything above
the feature rebuilt. `GradusScope` is keyed on the account id, so a new account
remounts the subtree and state from one account cannot structurally survive into
the next. A rotated token changes neither, so what is loaded stays loaded.

A route pushed onto the host's navigator builds outside the feature's subtree, so
the course detail re-exposes the controller the mount already owns rather than
creating a second one.

## Account isolation

The namespacing and migrations below apply to the standalone preference-backed
repository. NUmer supplies its own repository and stores GPA records in Hive.

Three mechanisms, because one is not enough:

1. **Scope lifetime.** A new account builds a new scope; the old controllers are
   disposed.
2. **Generation counter.** A load captures it at the start and refuses to write
   its result if it moved, which discards a request that was already in flight
   when the account changed.
3. **Namespaced storage.** Keys carry the schema version and the account:
   `gpa_v2_{accountId}_transcript`. A layout change discards old entries instead
   of misreading them, and one student's courses never surface for another.

The whole transcript - semesters, courses and their assignments - is one key and
one write, so a delete cannot land as a course without its semester. The
course-only layout that preceded semesters is read once from
`gpa_v1_{accountId}_courses` and carried into a single unnamed semester; the old
key is never written or destroyed, and the migration is per account like every
other key.

A host that has no accounts yet mounts the feature under `anonymousAccountId`,
and what is written there is adopted **once**, by the first real account to
arrive: the transcript is copied under that account's own key and
`gpa_v2_local_adopted` records the claim. The anonymous copy is left where it
is, as the pre-semester layout is, but the marker is what stops a second account
on a shared device inheriting a stranger's courses. An account that already has
a transcript of its own adopts nothing, so a claim can never overwrite real
data.

`accountId` is supplied by the host **alongside** the token provider and is never
derived from a token. A token must not be written to disk, not even as part of a key.

## Localization

ARB files and Flutter's own generator, because Russian needs four plural
categories and a map of strings cannot express that.

The feature installs its own delegate over whatever the host provides, so it
works inside a host that has never heard of it. The language comes from the
host's ambient locale; anything outside English, Kazakh and Russian falls back
to English. Generated Dart output is committed so consumers of the git package
can compile it.

User-facing text in the feature belongs in ARB. The boundary test catches
literal strings in `Text` and `SelectableText` in presentation files.

## Layout

One column on a phone, two once the window is wide enough for both to stay
readable. The breakpoints live in `gradus_feature/lib/src/presentation/gradus_responsive.dart` rather than
in the shared kit, because they are a decision about these screens.

Two widths, not one. `gradusReadingWidth` caps anything that is read as prose or
scanned as a single block - the summary card, the whole course detail - so a
label and its figure never end up a hand's width apart on a tablet. The course
grid may grow to `gradusGridWidth`, and the summary is left-aligned inside it so
both start at the same edge.

Cards are laid out with a `Wrap` rather than a grid: they are different heights,
and a grid would pad every one of them out to the tallest.

## Forms and the keyboard

A sheet on a phone gives up most of its height the moment the on-screen keyboard
arrives, and what is left is usually the wrong half. So every form runs focus
mode, from `numer_ui`: while a field holds the keyboard, everything that is not
that field folds away - heading, other fields, pickers, the gaps between them -
and the sheet's actions give way to a single Done button that puts the keyboard
away and brings the whole form back. The semester form has one field, so its own
Save stays instead and only the rest folds.

It keys on the keyboard being on screen, read from the view's insets, rather
than on focus alone. A field can hold focus with no keyboard showing - a
simulator with a hardware keyboard is the everyday case - and then there is no
height to recover, so nothing folds.

Folding takes a field out of the tree rather than hiding it, so the keyboard's
next-field key cannot find a node that is not mounted: each field names its
successor and `moveTo` opens that fold before asking for focus.

A folded field is also out of its `Form`, so `validate()` cannot see it. A form
with several fields therefore offers only Done from inside focus mode, and the
one-field form can save there because its field is the one still mounted.

The sheets open on the root navigator, above the feature's scopes, so
`showGradusFormSheet` re-exposes the strings and the controller to each form.

## Security boundaries

Two directions, and neither trusts the other's word for anything.

| Boundary | Must be enforced by | What the client does |
|---|---|---|
| Identity | The backend token resolver | Never persists the token, never infers identity |
| Role | The token resolver, rechecked per endpoint | Sends a credential, never a claim |
| Ownership | The authority that accepts writes | Hides affordances, handles refusal gracefully |
| Grade scale and GPA rules | The server, once records are stored | May compute locally for display; the stored value is the server's |
| Rate limiting | The server | Refuses a second submit while one is in flight |
| Text rendering | The client | Plain text only, bidi overrides and controls stripped |

| Boundary | Trusted | Not trusted |
|---|---|---|
| Client to API | Nothing the client sends | Identity, role, ownership, permissions, validation outcomes |
| Host to API | A credential the configured resolver accepts | Any claim the resolver does not itself produce |
| API to storage | Server-constructed queries | Client-supplied paths or keys |

### Controls, and how each is verified

A control with no test beside it is an intention. This table is the inventory;
the tests named in it are the evidence.

| # | Control | Where | Verified by | Status |
|---|---|---|---|---|
| 1 | `APP_ENV` is authoritative and defaults to production | `backend/app/config.py` | `backend/tests/unit/test_config.py::test_environment_defaults_to_production` | Implemented |
| 2 | Development auth refused in production | `backend/app/config.py` | `backend/tests/unit/test_config.py::test_development_auth_is_refused_in_production` | Implemented |
| 3 | Development tokens required, and must differ | `backend/app/config.py` | `backend/tests/unit/test_config.py::test_development_auth_requires_both_tokens`, `::test_student_and_operator_tokens_must_differ` | Implemented |
| 4 | API documentation refused in production | `backend/app/config.py` | `backend/tests/unit/test_config.py::test_api_documentation_is_refused_in_production` | Implemented |
| 5 | CORS from config: no wildcard, no credentials, HTTPS in production | `backend/app/config.py`, `backend/app/main.py` | `backend/tests/unit/test_config.py::test_wildcard_cors_origin_is_refused` and the malformed-origin cases | Implemented |
| 6 | Role comes from the resolved credential and is rechecked per endpoint | `backend/app/dependencies.py` | `backend/tests/unit/test_dependencies.py::test_a_client_cannot_claim_operator_status`, `::test_a_student_may_not_reach_an_operator_endpoint` | Implemented |
| 7 | Development resolver is a separate class, constant-time compare | `backend/app/infrastructure/auth/resolvers.py` | `backend/tests/unit/test_auth.py` | Implemented |
| 8 | Non-production host resolver verifies signature, issuer, expiry and the audience when configured | `backend/app/infrastructure/auth/resolvers.py` | `backend/tests/unit/test_auth.py::test_host_resolver_accepts_a_token_the_issuer_signed` and the rejection cases | Implemented |
| 8a | An unconfigured host resolver rejects every token rather than opening | `backend/app/infrastructure/auth/resolvers.py` | `backend/tests/unit/test_auth.py::test_host_resolver_rejects_every_token`, `::test_an_unconfigured_host_stays_closed_rather_than_open` | Implemented |
| 8b | Signing algorithm allowlisted; key material must match its family | `backend/app/config.py` | `backend/tests/unit/test_config.py::test_an_unlisted_signing_algorithm_is_refused`, `::test_a_public_key_cannot_be_used_as_an_hmac_secret` | Implemented |
| 8c | Operator status comes from a configured claim matching a configured value | `backend/app/infrastructure/auth/resolvers.py` | `backend/tests/unit/test_auth.py::test_a_token_cannot_claim_operator_status`, `::test_operator_status_comes_from_the_configured_claim` | Implemented |
| 8d | Firebase resolver verifies the ID token: RS256 signature, issuer, audience, expiry and a verified university email | `backend/app/infrastructure/auth/resolvers.py`, `numer_identity` | `backend/tests/unit/test_firebase_auth.py::test_a_verified_university_email_is_required`, `::test_a_token_that_cannot_be_trusted_is_refused`, `::test_a_forged_token_is_refused` | Implemented |
| 8e | Unavailable verification keys refuse with `503`, never accept | `backend/app/infrastructure/auth/resolvers.py` | `backend/tests/unit/test_firebase_auth.py::test_unavailable_keys_are_an_outage_rather_than_a_verdict` | Implemented |
| 8f | Firebase operator status comes only from the configured role in the roles list | `backend/app/infrastructure/auth/resolvers.py` | `backend/tests/unit/test_firebase_auth.py::test_the_operator_role_comes_from_the_roles_claim`, `::test_nothing_else_grants_the_operator_role` | Implemented |
| 8g | The `firebase` adapter requires a project id | `backend/app/config.py`, `deploy/preflight.sh` | `backend/tests/unit/test_config.py::test_firebase_auth_requires_a_project_id`; preflight not yet automated | Implemented |
| 8h | The adapter must be explicit, and production requires Firebase | `backend/app/config.py`, `deploy/preflight.sh` | `backend/tests/unit/test_config.py::test_the_auth_adapter_must_be_selected_explicitly`, `::test_host_auth_is_refused_in_production`, `backend/tests/unit/test_ci_policy.py::test_production_preflight_refuses_host_auth` | Implemented |
| 9 | Structured error envelope; no internal detail escapes | `backend/app/api/errors.py` | `backend/tests/unit/test_app.py::test_an_unexpected_error_leaks_nothing` | Implemented |
| 10 | Request ID validated on the way in, echoed on the way out | `backend/app/main.py` | `backend/tests/unit/test_app.py::test_a_hostile_request_id_is_replaced` | Implemented |
| 11 | Body cap enforced by counting bytes, not the declared length | `backend/app/main.py` | `backend/tests/unit/test_app.py::test_an_understated_content_length_does_not_bypass_the_cap` | Implemented |
| 11a | The token of an upload is verified before the body is read | `backend/app/main.py`, `backend/app/dependencies.py` | `backend/tests/unit/test_uploads.py::test_an_upload_without_a_valid_token_is_never_read` | Implemented |
| 11b | Uploads held at once are counted, a body has a total time to arrive, and uvicorn caps connections | `backend/app/infrastructure/guards.py`, `backend/app/api/body.py`, `backend/Dockerfile`, `docker/docker-compose.production.yml` | `backend/tests/unit/test_uploads.py` | Implemented |
| 12 | Security headers; HSTS only in production | `backend/app/main.py` | `backend/tests/unit/test_app.py::test_security_headers_are_present`, `::test_hsts_only_in_production` | Implemented |
| 13 | Idempotency and expected-version header validation | `backend/app/api/headers.py` | `backend/tests/unit/test_headers.py` | Header parsing implemented; syllabus draft reuse is covered below |
| 14 | Layer boundaries enforced by import scanning | `backend/tests/boundaries/`, `gradus_feature/test/boundaries/` | those suites | Implemented |
| 15 | No literal user-facing text outside the ARB files | `gradus_feature` | `gradus_feature/test/boundaries/layer_boundaries_test.dart` | Checks literal text widget arguments in presentation |
| 16 | Development access closed by default in every build | `gradus_app/lib/dev/dev_gate.dart` | `gradus_app/test/dev_gate_test.dart` | Implemented |
| 17 | No credential compiled into any artifact | `gradus_app/lib/dev/dev_gate.dart`, workflows | `gradus_app/test/dev_gate_test.dart::no development token is compiled in by default`, `backend/tests/unit/test_ci_policy.py::test_no_workflow_bakes_a_credential_into_a_build` | Implemented |
| 18 | Actions pinned to commit SHAs; scanners checksum-verified | `.github/workflows/ci.yml` | `backend/tests/unit/test_ci_policy.py` | Implemented |
| 19 | Secret scanning over full history; dependency advisory scanning, on every change and weekly | `.github/workflows/ci.yml` | `backend/tests/unit/test_ci_policy.py::test_secret_and_dependency_scanning_run`, `::test_the_scan_runs_weekly_and_never_stands_in_for_the_tests` | Implemented |
| 20 | Container hardening: non-root, read-only, all capabilities dropped, memory, processor and process count capped | `backend/Dockerfile`, `docker/docker-compose.production.yml` | not yet automated | Implemented, unverified |
| 20a | Deployment refuses a development mechanism, a credential or a dirty tree | `deploy/preflight.sh` | not yet automated | Implemented, unverified |
| 21 | Per-account rate limit on syllabus extraction, failing closed | `backend/app/infrastructure/guards.py` | `backend/tests/unit/test_guards.py::test_a_caller_is_refused_once_the_allowance_is_spent`, `::test_a_limiter_that_cannot_decide_refuses_rather_than_allows` | Implemented, in process only |
| 21a | Shared and per-account daily budgets charged together before model extraction; a full shared budget is checked before the per-account rate limit | `backend/app/application/syllabus_service.py`, `backend/app/infrastructure/guards.py` | `backend/tests/unit/test_syllabus_api.py::test_the_daily_budget_is_shared_across_accounts`, `::test_one_account_can_only_spend_its_daily_allowance`, `::test_a_full_global_budget_does_not_spend_the_account_rate_limit` | Implemented, in process only |
| 22 | Backups and restore | - | - | **Not built**: nothing is stored server-side to back up. Required in the same commit as the first server-side write; the shape it takes is in INFRASTRUCTURE.md |
| 23 | Uploaded document capped by size, pages and extracted characters | `backend/app/domain/syllabus.py`, `backend/app/infrastructure/documents/word.py` | `backend/tests/unit/test_syllabus_domain.py`, `backend/tests/unit/test_syllabus_documents.py::test_extracted_text_is_capped` | Implemented |
| 23a | Word archives checked for expanded size and member compression ratios before parsing | `backend/app/infrastructure/documents/word.py` | `backend/tests/unit/test_syllabus_documents.py::test_a_word_archive_over_its_limits_is_refused_before_parsing` | Implemented |
| 23b | A document is read in a child process with processor, memory and wall limits, no environment and no error output; one at a time, the rest wait in a short queue | `backend/app/infrastructure/documents/reader.py`, `backend/app/infrastructure/documents/worker.py` | `backend/tests/unit/test_syllabus_documents.py` | Implemented |
| 24 | A document is identified by its bytes, not its declared type | `backend/app/domain/syllabus.py` | `backend/tests/unit/test_syllabus_api.py::test_a_file_of_an_unsupported_type_is_refused` | Implemented |
| 25 | Extracted text stripped of controls, bidi overrides and zero-width characters, on both sides | `backend/app/domain/syllabus.py`, `gradus_feature/lib/src/domain/syllabus.dart` | `backend/tests/unit/test_syllabus_domain.py`, `gradus_feature/test/domain/syllabus_test.dart` | Implemented |
| 26 | Model output is data: no tools on the call, and nothing it returns names an id, a key or an endpoint | `backend/app/infrastructure/syllabus/extractor.py` | `backend/tests/unit/test_syllabus_extractor.py::test_the_document_is_quoted_rather_than_handed_over_as_instructions`, `::test_hostile_model_output_is_cleaned_before_it_leaves` | Implemented |
| 27 | A completed upload can be reused on retry | `backend/app/infrastructure/guards.py` | `backend/tests/unit/test_syllabus_api.py::test_a_repeated_key_is_not_paid_for_twice` | In process only; concurrent uploads can both call the model |

### Development access

The standalone host uses a role-specific development session. Both access flags default to false. A debug build needs
`ENABLE_DEV_ACCESS`, and a release build also needs
`ALLOW_STANDALONE_DEV_ACCESS`. No workflow passes either, and no workflow passes
a token, which `backend/tests/unit/test_ci_policy.py` enforces.

Development tokens have no default value in source. A session with no token for
its selected role stays closed. This is deliberate: a default that looks like a
credential is a copy-paste hazard and a scanner false positive, and a build that
forgets one should fail closed rather than open with a known value.

| Mechanism | Guard | In a distributed build |
|---|---|---|
| Development auth adapter | Refused when `APP_ENV=production` | Never |
| Standalone host access | Two defines, both default false | Never; enforced by `backend/tests/unit/test_ci_policy.py` |
| Plain HTTP to a local backend | Debug build and a loopback host only | Never; a release build refuses it, pinned by `gradus_app/test/host_config_test.dart` |
| In-memory repository | Selected by the caller of `GradusFeature` | Never the default in a remote build |
| API documentation | Refused when `APP_ENV=production` | Never |

### Known limitations

Read this before assuming the service is deployable.

- **The product is only partly specified.** `docs/PRODUCT.md` records what is built
  and what is still open. The grade scale is no longer among the open parts: the
  points are the registrar's published table and the cutoffs are the ones every
  syllabus in `backend/evals/` prints. What remains is that those cutoffs are
  faculty discretion rather than a university rule, so a course may print its
  own. NU's administrative grades are all carried, and a grade that earns no
  points stands over marked work rather than being overridden by a percentage.
- **Automated Firebase tests use a static key and synthetic tokens.** They
  exercise the verifier without live Firebase traffic.
- **A Firebase token is trusted until it expires.** There is no revocation
  check, so a disabled or deleted account, and a removed role, keep working for
  up to an hour.
- **Gradus has no persistent backend storage.** NUmer owns transcript
  persistence and sync. The standalone host uses device preferences, so
  deleting its app data removes its copy. The Gradus readiness check reports
  process status without probing its external dependencies.
- **Limits and draft caching are per process.** Each replica has its own
  rate limits, daily budgets and cache. Scaling horizontally requires
  a shared store to enforce the same limits and reuse drafts across replicas.
  The limiter refuses when it cannot decide. A retry can reuse a completed
  draft still in the cache. Concurrent calls can both miss the cache.
- **A syllabus leaves the device.** The document is uploaded to this service and
  its text is sent to the configured model provider - Gemini by default - to be
  read. Syllabi are public course documents rather than student records and
  the service keeps the resulting draft temporarily in memory. The import card
  does not disclose the upload before it happens.
- **Extraction quality varies with the document.** Syllabi share no layout; the
  four seen so far span the NU Course Specification Form and one instructor's
  free-form document, and the table changes again with the instructor and the
  term for the same course. A partial fill is a normal outcome, the course title is the field most
  often wrong, and the assessment table is the part that reads most reliably.
  Nothing is applied without the student confirming it.
- **Extraction is measured on five documents, which is not many.** The
  extractor talks to a `StructuredModelClient`, and there are two adapters
  behind it: Anthropic, and one covering every OpenAI-compatible endpoint, which
  is how OpenAI, Gemini and DeepSeek are reached. The default is
  `gemini-3.1-flash-lite` on the second one, and it has now been run:
  `backend/evals/` scores every field and every assessment row exact across five
  documents, one of them a Word document that scores the same as its own PDF
  conversion. The
  compatibility endpoint carries a schema of almost entirely optional fields
  intact, which was the thing in doubt.

  What that does not establish is behaviour on a document unlike these four.
  The sample is two templates - one institutional form seen in three terms, and
  one free-form document - so it shows the right assessment table being found
  next to a letter-grade table and a weekly schedule, and nothing about a layout
  no one has tried yet. A scanned syllabus still cannot be read at all. A page
  cap bounds a PDF, but a Word document has no pages until something lays it
  out, so there the character cap is the only bound.

  The failure stays safe rather than silent: a model that answers off-schema
  produces nothing to parse, and the endpoint returns `extraction_unavailable`
  instead of a draft. A student sees a refusal, never a wrong grade. What it
  does cost them is a slot in their extraction allowance, which is claimed
  before the call.

  Latency is the part worth watching: the measured calls ranged from 2.6 to
  14.0 seconds, and the student is waiting through it.
- **No projected grade.** Assuming the current average continues over the
  remaining weight evaluates to the current average itself, so shipping it as a
  separate figure would dress a restatement up as a forecast. `Max possible` is
  a bound and says what it assumes. See PRODUCT.md.
- **No golden tests or device integration tests.** The test suites below cover
  the package and backend in isolation.

### Threat model

| Threat | Control | Remaining boundary |
|---|---|---|
| Forged role or identity | Request bodies contain neither; both come from the resolved credential, and operator access is rechecked per endpoint | Automated tests use synthetic tokens; a revoked account or role lasts until the token expires |
| A syllabus carrying instructions aimed at the model | The document is quoted as data with a system prompt that says so; the model is given no tools, and nothing it returns selects an identifier, a storage key, a semester or an endpoint; every returned value is sanitised and range-checked on both sides | A model can still be talked into a wrong extraction, which is why the student confirms the draft rather than it being applied |
| A document that expands or never ends | Upload bytes, Word archive expansion, PDF pages and extracted characters are capped. Parsing runs in a child process that is ended at its processor, memory or wall limit | One account can keep the only reader busy for as long as its rate limit allows |
| A token forged by swapping its algorithm | The `firebase` adapter accepts RS256 only; the `host` adapter takes one algorithm from an allowlist that excludes `none`, and an HS secret and an asymmetric public key cannot be configured together | Depends on the issuer keeping its signing key secret |
| Development access in a shipped build | Two defines, both defaulting to false, plus a CI-policy test asserting no workflow sets them | A local build can still enable them deliberately |
| Credential baked into an artifact | No default token in source; a CI-policy test rejects any credential build define | Nothing stops a developer passing one by hand locally |
| A legacy adapter reaching production | Production config and preflight require Firebase | The deployment must set `APP_ENV=production` |
| Oversized, lying or unfinished request bodies | An upload is read only after its token is verified; bytes are counted as they arrive, within a total time, for a limited number of uploads at once | One account can take every upload place for as long as its bodies take to arrive |
| Extraction spending across many accounts | Only verified university accounts may extract in production. The per-account rate limit and both daily budgets apply | Each process has its own budget counters and resets them on restart |
| Log and response leakage | Access logs off, fixed message for unhandled errors, validation details carry locations and types but no submitted values | No structured log shipping yet |
| Malformed correlation identifiers | `X-Request-ID` is pattern-checked and replaced when it does not match | - |
| Cross-origin abuse | Origins from config, validated, no wildcard, no credentials, HTTPS required in production | - |
| Replayed or duplicate mutations | Syllabus extraction parses `Idempotency-Key` and can reuse a completed draft | The cache is per process and does not lock concurrent calls |
| Stale edits | `If-Match` parsing exists and is tested | No versioned resource exists yet |

To report a vulnerability, use a private GitHub security advisory, or contact the
repository owner privately. Do not include secrets or real student data.

## Testing strategy

| Suite | Proves |
|---|---|
| `gradus_feature/test/domain` | Credit weighting, letters that earn no points, undefined-versus-zero, weighted contributions, unallocated weight, exact weight totals, entity validation |
| `gradus_feature/test/application` | Add, edit, remove across semesters, courses and assignments; semester selection; rollback on a failed write; discarding a superseded load |
| `gradus_feature/test/data` | Round trips, corrupt entries, migration from the course-only layout, account separation, no token in a storage key |
| `gradus_feature/test/presentation` | Screens, forms, empty and error states, semantics labels, column counts and content widths at three viewport sizes |
| `gradus_feature/test/boundaries` | Layer rules, single wiring point, no literal user-facing text |
| `gradus_app/test` | The development gate is closed by default and carries no token |
| `backend/tests/unit` | Config guards, resolver behaviour, error envelope, body caps, header validation, role separation |
| `backend/tests/boundaries` | Layer rules, by parsing imports |

The tests that matter most assert that something is *absent*: an internal
detail missing from a 500 response, a role missing from anything the client can
send, a token missing from a default build.
