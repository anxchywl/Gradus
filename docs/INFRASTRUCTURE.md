# Gradus Infrastructure

Toolchain, running, checks, builds and environments. Architecture rationale is in
[ARCHITECTURE.md](./ARCHITECTURE.md); product rules in [PRODUCT.md](./PRODUCT.md).

## Toolchain

Python 3.12 with `uv`, Flutter 3.38.5, Docker with Compose. Dependencies are
locked for the backend and standalone app. CI uses `--frozen` for the
backend. Flutter resolves the feature separately and commits only the app
lockfile, `gradus_app/pubspec.lock`.

Two dependencies come from the public NUmer repository by git tag:
`numer-identity` for the backend and `numer_ui` for the Flutter packages.
The backend image installs git in its build stage only.

## Repository layout

```text
gradus_feature/  the embeddable feature
gradus_app/      standalone host
backend/      FastAPI service
docker/       local, production and shared-host Compose definitions
deploy/       preflight, deployment and its rollback
scripts/      verify.sh and the coverage floor
```

## Local setup

```bash
cp .env.example .env          # then fill in the empty values

uv sync --project backend --extra dev
uv run --project backend uvicorn app.main:create_app --factory --app-dir backend --reload --port 8000
```

Run it from the repository root so the service can read `.env` from the working
directory. Startup requires an explicit `AUTH_ADAPTER`. `APP_ENV` defaults to
`production`.

The app is built by a factory rather than at import, so importing
`app.main` never requires a configured environment.

For the standalone Flutter host, set the example values in your shell before
passing them as development defines. They are build
arguments, not runtime variables, and never belong to a build that leaves this
machine:

```bash
cd gradus_app
flutter run \
  --dart-define=ENABLE_DEV_ACCESS=true \
  --dart-define=GRADUS_ACCESS_TOKEN="$GRADUS_ACCESS_TOKEN" \
  --dart-define=GRADUS_OPERATOR_ACCESS_TOKEN="$GRADUS_OPERATOR_ACCESS_TOKEN" \
  --dart-define=GRADUS_BACKEND=remote \
  --dart-define=GRADUS_API_BASE_URL="$GRADUS_API_BASE_URL"
```

| Define | Default | Meaning |
|---|---|---|
| `ENABLE_DEV_ACCESS` | `false` | Requests access to the standalone host |
| `GRADUS_ACCESS_TOKEN` | none | Development student token, passed unchanged to the backend |
| `GRADUS_OPERATOR_ACCESS_TOKEN` | none | Distinct development operator token |
| `GRADUS_BACKEND` | `sample` | Both modes store transcripts in device preferences; `remote` enables syllabus import |
| `GRADUS_API_BASE_URL` | none | The backend `remote` reads syllabi through |

Neither token has a default. The selected role needs its own token, including
in sample mode. Remote mode requires an HTTPS base URL, except that debug
builds allow loopback HTTP. An Android emulator can use
`adb reverse tcp:8000 tcp:8000` to reach a local backend through loopback.
Invalid remote configuration closes the standalone host.

Long-press to switch between the student and operator development sessions.
The backend resolves permissions from the selected token. Standalone access
requires `ENABLE_DEV_ACCESS`, and release builds additionally require
`ALLOW_STANDALONE_DEV_ACCESS`.

## Checks

One command runs the formatting, analysis, tests and coverage floors of CI. It
omits the CI-only jobs listed below:

```bash
./scripts/verify.sh
```

| Stage | Command |
|---|---|
| Backend format | `uv run --frozen ruff format --check app evals tests` |
| Backend lint | `uv run --frozen ruff check app evals tests` |
| Backend types | `uv run --frozen mypy app` |
| Backend scan | `uv run --frozen bandit -q -r app` |
| Backend tests | `uv run --frozen pytest --cov=app --cov-report=term-missing --cov-fail-under=90 -q` |
| Localizations | `cd gradus_feature && flutter pub get && flutter gen-l10n` |
| Client format | `dart format --output=none --set-exit-if-changed lib test` |
| Client analyze | `flutter analyze --no-pub --fatal-infos` |
| Client tests | `flutter test --no-pub --coverage --reporter=failures-only` in the feature; `flutter test --no-pub --reporter=failures-only` in the app |
| Client coverage | `./scripts/coverage_floor.sh gradus_feature/coverage/lcov.info 85` |

CI additionally runs gitleaks over the full history, osv-scanner on both
lockfiles, an Android debug build, ShellCheck, Compose validation and a Docker
build. The two scans also run every Monday, because a new advisory arrives
without a commit; that run skips every other job, and the deploy guard ignores
it. Both scanner binaries are checksum-verified before they run, and every
action is pinned to a commit SHA;
`backend/tests/unit/test_ci_policy.py` fails the build if either stops being
true.

The local verify uses fake model replies and synthetic identity tokens. It
does not validate a deployed environment.

## Secrets

The service reads `SYLLABUS_API_KEY` as a `SecretStr` from its environment.
Without it, extraction is unavailable and the service still starts. The
non-production `host` adapter can use a JWT signing secret.

Never in source, never in a build define, never in a log, never in a URL.
`.env` is git-ignored; `.env.example` and `deploy/production.env.example` carry
setting names, example defaults and empty credential placeholders. gitleaks scans the full history on every CI
run.

Development tokens have no default value, for the reason given under
[development access](./ARCHITECTURE.md#development-access).

## Choosing an extraction model

`SYLLABUS_PROVIDER` selects one of `anthropic`, `openai`, `gemini` or
`deepseek`. The last three speak the same wire protocol, so they share one
adapter. The documented extraction baseline uses Gemini.

`backend/evals/` measures whether a model extracts the assessment table and
course fields correctly.

```bash
cd backend
SYLLABUS_API_KEY="$SYLLABUS_API_KEY" uv run python -m evals.run \
  --provider gemini --model gemini-3.1-flash-lite \
  --repeat 3 --price-in 0.25 --price-out 1.50
```

Set `SYLLABUS_API_KEY` in your shell before running the evaluation.

It runs the same reader, prompt and schema the service uses, so what it measures
is the pipeline rather than a copy of it. Each case is one document:
a JSON file in `backend/evals/cases/` holds the expected values, and the file
it names sits in `backend/evals/corpus/`, which is **not committed** - a syllabus carries an instructor's
name and contact details, and the expectations are enough to reproduce a run
without it. A case whose document is absent is skipped rather than failed.

The same course from another instructor, or the same instructor in another term,
is a **separate case**: the assessment table changes with both. Name cases so that
is visible, as in `math273-2026f-a`, and set `template` so the report can group
documents that share a layout apart from the free-form ones.

A run is scored on the assessment table first, because that is what the import
exists for. Weights are compared as a multiset: rows named differently still
count, and a table whose rows were split or invented does not, even when the
total still reaches 100. `--repeat` runs every case several times, since one
sample of a model is an anecdote.

This costs money on every run, so it is not part of `scripts/verify.sh` and CI never
runs it.

## Adding user-facing text

Add the key to all three ARB files under `gradus_feature/lib/src/l10n/arb/`,
English first, then:

```bash
cd gradus_feature && flutter gen-l10n
```

Commit the generated Dart output with the ARB changes. A string that exists in only one language is
a build failure waiting to happen, and no literal user-facing text may appear
outside the ARB files - a boundary test enforces that.

## Adding a repository

Define the interface in `gradus_feature/lib/src/domain/repositories.dart`, implement
it under `gradus_feature/lib/src/data/`, and wire it in
`gradus_feature/lib/src/config/gradus_scope.dart`. Keep concrete implementations
out of the application, domain and presentation layers.

## Builds

```bash
cd gradus_app
flutter build apk --debug
flutter build apk --release
```

The release command above supplies no development defines or token, so the
standalone screen remains closed. That is correct: what ships is the feature itself, not this
development scaffolding.

## Environments

| Environment | `APP_ENV` | Auth adapter | Docs |
|---|---|---|---|
| Local | `development` | `development` | optional |
| CI | `test` | `development` | disabled |
| Production | `production` | `firebase` | disabled |

`APP_ENV=production` requires `AUTH_ADAPTER=firebase` and `FIREBASE_PROJECT_ID`.
Production deployment preflight checks these settings as well. Run staging with
`APP_ENV=production` to apply the same checks. Operators must sign in with a
verified `@nu.edu.kz` account that has the configured operator role. See
[backend identity](./ARCHITECTURE.md#backend-identity).

`SYLLABUS_DAILY_EXTRACTION_BUDGET` caps model extraction attempts across all
accounts, and `SYLLABUS_ACCOUNT_DAILY_EXTRACTION_BUDGET` caps attempts per
account. Both use a rolling 24-hour window, require positive integers, and
default to 600 and 10 respectively. Cached drafts and documents rejected before
model extraction spend neither budget. Both are in-memory soft caps. Each
process has its own counters, which reset on restart. Set a spending limit in the
provider's console as well, since that one does not depend on this process.

`SYLLABUS_TIMEOUT_SECONDS` (45) is the time for the whole model call, which is
never repeated. The app waits 60 seconds for an import, so keep this below that.

An upload stays in memory from its first byte to its answer, so
`SYLLABUS_CONCURRENT_UPLOADS` (8) times `SYLLABUS_DOCUMENT_MAX_BYTES` is memory
the container must have. The next upload is told to try again. A body has
`REQUEST_BODY_TIMEOUT_SECONDS` (30) to arrive. uvicorn starts with
`--limit-concurrency 64`, which counts idle connections and health checks too,
so it stays well above the uploads.

Each document is read in a child process, `SYLLABUS_READER_PROCESSES` (1) at a
time. It is ended after `SYLLABUS_READER_CPU_SECONDS` (5) of processor time,
`SYLLABUS_READER_WALL_SECONDS` (10) in all, or past
`SYLLABUS_READER_MEMORY_BYTES` (128 MiB) of address space, and the document is
answered as `document_unreadable`. `SYLLABUS_READER_QUEUE` (7) others wait up to
`SYLLABUS_READER_QUEUE_SECONDS` (10) and are then told to try again. The service
and one reader fit 256 MiB; raise the container limit before the process count.

Firebase verification needs outbound HTTPS to fetch signing keys.

## Deployment

The service is stateless: one container, no database, no volume, nothing to
migrate and nothing to restore. It needs `SYLLABUS_API_KEY` in its environment
to read a syllabus; without one it starts and serves health, and the extraction
endpoint refuses. It shares a host with four other projects, so it
is capped at 256 MiB, three quarters of a core and 128 processes, and publishes no port of its own.

A push to `main` deploys by itself once every CI job passed, when something
under `backend/`, `docker/` or `deploy/` changed and the repository variable
`DEPLOY_ENABLED` is `true`. A Flutter change never touches the server, and a tag
deploys nothing. The host has one deploy lock for all modules, so two never
build at once. `Deploy` refuses before it touches anything if a secret is
missing or if the host key does not match. Started by hand it can deploy an
earlier commit, which is how a rollback goes out, and it requires that CI passed
on that exact commit. `backend/tests/unit/test_ci_policy.py` fails the build if
one of these guards is removed.

Deploying by hand does the same thing from the host itself:

```bash
ENV_FILE="$GRADUS_PRODUCTION_ENV_FILE" ./deploy/deploy.sh
```

### What a deployment needs before it can work

The deployment workflow expects the following repository settings.

| Secret or variable | Where | What it is |
|---|---|---|
| `SSH_HOST` | secret | the shared host |
| `SSH_USER` | secret | the account that owns the checkout and may run docker |
| `SSH_PRIVATE_KEY` | secret | a private key whose public half is in that account's `authorized_keys` |
| `SSH_KNOWN_HOSTS` | secret | `ssh-keyscan` output for the host, so the key is pinned |
| `DEPLOY_PATH` | secret | the repository checkout on that host |
| `GRADUS_API_DOMAIN` | variable | the name the proxy serves, checked from outside after the deploy |

The first four names match the ones the sibling projects already deploy with, so
one key and one keyscan serve every repository on that host.

Deployment expects a checkout at `DEPLOY_PATH`, a production environment file,
and a reverse proxy configured for the service.

Before deploying, set `AUTH_ADAPTER=firebase` and `FIREBASE_PROJECT_ID` and
remove legacy `HOST_JWT_*`, `HOST_SUBJECT_CLAIM` and `HOST_OPERATOR_*` entries
from the production environment file. Automatic image rollback reuses that file,
so the rollback image must support Firebase.

`deploy/deploy.sh` detects a shared proxy container unless a deployment target
is supplied. The shared-host override in `docker/docker-compose.shared-host.yml`
joins the external proxy network for ingress. Neither production Compose
configuration publishes a host port. Preflight checks for a clean tree,
production `APP_ENV`, disabled API docs, no development tokens, and valid
settings for the selected adapter. The shared target also requires the proxy
network. On failure after the new image is built, the deploy script attempts
to restore the previous image if one exists.


## Not built yet

Deliberately absent, so nobody assumes otherwise:

- **Images are built on the host rather than in CI**, so the artifact a
  deployment runs is not the artifact CI tested - only the revision is pinned,
  not the build.
- **Rollback can restore a broken image.** `deploy/deploy.sh` remembers whichever image
  was running and puts it back on failure. When that image was itself failing,
  the rollback lands on a second failure rather than a working service, which is
  exactly what happened on the way to `v0.1.2`.
- **Migrations and backups.** Neither exists, because nothing is stored. If
  server-side persistence is ever chosen (open decision 3 in PRODUCT.md), both
  are required before the first production write - not after it.

  The backup is not a design question when it comes: the sibling projects
  already run one, and this takes the same shape rather than a new one. A
  sidecar container on the database's own network, on a nightly cron, holding no
  application code: `pg_dump --format custom`, proved restorable with
  `pg_restore --list` before the file is named final, `sha256sum` beside it,
  `age`-encrypted and copied to object storage when one is configured, and
  anything past the retention window deleted. A separate verify script fails
  when the newest dump is missing, fails its checksum, does not list, or is
  older than a day, so a backup that silently stopped is an alarm rather than a
  discovery during a restore. A restore drill belongs in the same commit.

  Nothing of this is written here yet, deliberately: a dump of a database that
  does not exist is a script nobody can run and nobody has tested.
- **Monitoring and alerting.**
