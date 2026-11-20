# Gradus Infrastructure

Toolchain, running, checks, builds and environments. Architecture rationale is in
[ARCHITECTURE.md](./ARCHITECTURE.md); product rules in [PRODUCT.md](./PRODUCT.md).

## Toolchain

Python 3.12 with `uv`, Flutter 3.38.5, Docker with Compose. Dependencies are
locked and committed; CI installs with `--frozen`. Only the application lockfile
(`gradus_app/pubspec.lock`) is committed on the Flutter side; the library packages
resolve through it.

Two dependencies come from tags of the public NUmer repository rather than a
package index, so resolving them needs `git` and access to github.com:
`numer-identity` for the backend and `numer_ui` for the Flutter packages. The
image installs `git` in its build stage only; the stage that runs has none.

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

Run it from the repository root. Settings read `.env` from the working directory,
and that is where the file lives; started from `backend/`, the service finds no
`.env`, comes up as production with the host adapter and no syllabus key, and
refuses every token.

The app is built by a factory rather than at import, so importing
`app.main` never requires a configured environment.

For the standalone Flutter host, supply the development defines. They are build
arguments, not runtime variables, and never belong to a build that leaves this
machine:

```bash
cd gradus_app
flutter run \
  --dart-define=ENABLE_DEV_ACCESS=true \
  --dart-define=GRADUS_ACCESS_TOKEN="$DEVELOPMENT_AUTH_TOKEN" \
  --dart-define=GRADUS_OPERATOR_ACCESS_TOKEN="$DEVELOPMENT_OPERATOR_AUTH_TOKEN" \
  --dart-define=GRADUS_BACKEND=remote \
  --dart-define=GRADUS_API_BASE_URL=http://localhost:8000
```

| Define | Default | Meaning |
|---|---|---|
| `ENABLE_DEV_ACCESS` | `false` | Opens the standalone host with a placeholder session |
| `GRADUS_ACCESS_TOKEN` | none | Development student token, passed unchanged to the backend |
| `GRADUS_OPERATOR_ACCESS_TOKEN` | none | Distinct development operator token |
| `GRADUS_BACKEND` | `sample` | `sample` keeps everything on the device; `remote` enables syllabus import |
| `GRADUS_API_BASE_URL` | none | The backend `remote` reads syllabi through |

Neither token has a default, so a build that forgets one fails closed rather
than opening with a known credential. `GRADUS_API_BASE_URL` must be https unless
it is a backend on this machine reached from a debug build. An Android emulator sees this machine as
`10.0.2.2`, which that rule refuses, so forward the port with
`adb reverse tcp:8000 tcp:8000` and keep `localhost`. A mistyped value shows a
closed screen rather than quietly running without a backend.

Long-press anywhere to switch between the student and operator development
sessions. That changes which token is sent; the backend decides what the token
may do. Without `ENABLE_DEV_ACCESS` the host shows a closed screen, and without
a token it says so.

## Checks

One command runs the formatting, analysis, tests and coverage floors of CI. It
does not run the Android build, shellcheck, the Docker build, gitleaks or the
deployment validation:

```bash
./scripts/verify.sh
```

| Stage | Command |
|---|---|
| Backend format | `uv run --frozen ruff format --check app evals tests` |
| Backend lint | `uv run --frozen ruff check app evals tests` |
| Backend types | `uv run --frozen mypy app` |
| Backend scan | `uv run --frozen bandit -q -r app` |
| Backend tests | `uv run --frozen pytest --cov=app --cov-fail-under=90 -q` |
| Localizations | `cd gradus_feature && flutter gen-l10n` |
| Client format | `dart format --output=none --set-exit-if-changed lib test` |
| Client analyze | `flutter analyze --no-pub --fatal-infos` |
| Client tests | `flutter test --no-pub --coverage` |
| Client coverage | `./scripts/coverage_floor.sh gradus_feature/coverage/lcov.info 85` |

CI additionally runs gitleaks over the full history, osv-scanner on both
lockfiles, and a debug Android build. Both scanner binaries are checksum-verified
before they run, and every action is pinned to a commit SHA;
`backend/tests/unit/test_ci_policy.py` fails the build if either stops being
true.

Passing checks demonstrate only the covered behaviour. Nothing here has been
exercised against a real database, a real host identity provider, or a deployed
environment.

## Secrets

`SYLLABUS_API_KEY` is the only credential this service holds. It lives in
`.env.production` on the server as a `SecretStr`, is never compiled into a client
build, and with it absent the extraction endpoint refuses rather than the service
failing to start.

Never in source, never in a build define, never in a log, never in a URL.
`.env` is git-ignored; `.env.example` and `deploy/production.env.example` carry
names and empty placeholders only. gitleaks scans the full history on every CI
run.

Development tokens have no default value, for the reason given under
[development access](./ARCHITECTURE.md#development-access).

## Choosing an extraction model

`SYLLABUS_PROVIDER` selects one of `anthropic`, `openai`, `gemini` or
`deepseek`. The last three speak the same wire protocol, so they share one
adapter and differ only by endpoint and model id; only the first has ever made
a real call.

Which one to use is an accuracy question, not a price question. At any plausible
number of students the difference between the cheapest and the dearest option is
tens of dollars a year, and what varies between them is whether they find the
right assessment table in a document that buries it among four other tables.
`backend/evals/` answers that question with measurements.

```bash
cd backend
SYLLABUS_API_KEY=... uv run python -m evals.run \
  --provider gemini --model gemini-3.1-flash-lite \
  --repeat 3 --price-in 0.25 --price-out 1.50
```

It runs the same reader, prompt and schema the service uses, so what it measures
is the pipeline rather than a copy of it. Each case is one document:
`evals/cases/<name>.json` holds the expected values, and the file it names sits in
`evals/corpus/`, which is **not committed** - a syllabus carries an instructor's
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

This costs money on every run, so it is not part of `verify.sh` and CI never
runs it.

## Adding user-facing text

Add the key to all three ARB files under `gradus_feature/lib/src/l10n/arb/`,
English first, then:

```bash
cd gradus_feature && flutter gen-l10n
```

Generated output is not committed. A string that exists in only one language is
a build failure waiting to happen, and no literal user-facing text may appear
outside the ARB files - a boundary test enforces that.

## Adding a repository

Define the interface in `gradus_feature/lib/src/domain/repositories.dart`, implement
it under `data/`, and wire it in `GradusScope`. Nothing above `data/` may name an
implementation, and a boundary test fails the build if it does.

## Builds

```bash
cd gradus_app
flutter build apk --debug
flutter build apk --release
```

A release build carries no development define and no token, so it refuses to
open on its own. That is correct: what ships is the feature itself, not this
development scaffolding.

## Environments

| Environment | `APP_ENV` | Auth adapter | Docs |
|---|---|---|---|
| Local | `development` | `development` | optional |
| CI | `test` | `development` | disabled |
| Staging | `production` | `firebase` | disabled |
| Production | `production` | `firebase` | disabled |

Staging and production both require `FIREBASE_PROJECT_ID`, and
`deploy/preflight.sh` refuses to ship without it. The `host` adapter is
deprecated: preflight still accepts it, with an issuer and a key, as the rollback
for one release. What each adapter verifies is under
[backend identity](./ARCHITECTURE.md#backend-identity).

The service needs outbound https to googleapis.com to fetch the keys a Firebase
token is verified with.

## Deployment

The service is stateless: one container, no database, no volume, nothing to
migrate and nothing to restore. It needs `SYLLABUS_API_KEY` in its environment
to read a syllabus; without one it starts and serves health, and the extraction
endpoint refuses. It shares a host with four other projects, so it
is capped at 256 MiB and publishes no port of its own.

A tag matching `v*.*.*` deploys; a push to `main` only validates. The `Deploy`
workflow refuses before it touches anything if a secret is missing, if CI has
not passed on that exact revision, or if the host key does not match, and
`test_ci_policy.py` fails the build if any of those three guards is removed.
`workflow_dispatch` runs the same job without a new tag, which is how a rollback
goes out.

Deploying by hand does the same thing from the host itself:

```bash
ENV_FILE=/path/to/.env.production ./deploy/deploy.sh
```

### What a deployment needs before it can work

Nothing here has been done, so the workflow will refuse at its first step. It is
written down rather than discovered later.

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

On the host: the repository checked out at `DEPLOY_PATH`, a filled
`.env.production` beside it, and a Caddy site block for the domain reverse
proxying `gradus-backend-1:8000`.

All of that is in place, and `v0.1.2` is deployed. It runs the `host` adapter
with an issuer of this project's own: an HS256 secret held only in
`.env.production`. Moving to `firebase` means setting `AUTH_ADAPTER=firebase` and
`FIREBASE_PROJECT_ID` in that file before deploying a release that knows the
adapter. Keep the `HOST_JWT_*` values for as long as the rollback is wanted:
a release without the adapter, `v0.1.2` included, refuses to start with
`AUTH_ADAPTER=firebase`, so going back to one means setting `AUTH_ADAPTER=host`
too. The automatic image rollback reuses the same file, so it cannot restore such
a release on its own.

`deploy.sh` detects whether another project's Caddy already owns 80 and 443. If
it does, the service joins that proxy's network for ingress only through
`docker/docker-compose.shared-host.yml`; if it does not, it publishes its own
port. Preflight runs first and refuses a dirty tree, a non-production `APP_ENV`,
a development adapter, a development token, enabled API documentation, a missing
Firebase project id or, for the `host` adapter, a missing issuer or key, or a
missing proxy network. A failed deployment restores the
previous image.

The proxy needs a site block for `GRADUS_API_DOMAIN` reverse-proxying
`gradus-backend-1:8000`. The proxy that owns 80 and 443 on that host is the one
the wished project runs, so the block belongs in that repository's
`infra/caddy/Caddyfile.production`, beside the blocks it already serves.

## Not built yet

Deliberately absent, so nobody assumes otherwise:

- **Images are built on the host rather than in CI**, so the artifact a
  deployment runs is not the artifact CI tested - only the revision is pinned,
  not the build.
- **Rollback can restore a broken image.** `deploy.sh` remembers whichever image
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
