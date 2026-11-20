# Gradus

A GPA tracker for university students. Organise courses into semesters, grade
each one from assignments entered by hand or read out of the course syllabus,
and see a credit-weighted average. NUmer hosts Gradus as GPA in its Study tab.

> **Work in progress.** The app runs and the grade rules are settled, but the
> backend is a thin service rather than a finished one, and several parts named
> below are not built yet. [Limits](#limits) says which.

## Features

- Courses grouped into semesters, with term and cumulative averages apart
- A course grade built from its assignments, counting only work that is marked
- Fill a course in from its syllabus, PDF or Word: the assessment table is read
  and proposed for the student to confirm
- English, Russian and Kazakh

## Getting started

Flutter 3.38.5, Python 3.12, `uv`, Docker, and Android or iOS tooling. Web and
desktop are not supported.

To run the standalone sample, set `GRADUS_ACCESS_TOKEN` in your shell to a
local development token, then run:

```bash
cd gradus_app && flutter run --dart-define=ENABLE_DEV_ACCESS=true \
  --dart-define=GRADUS_ACCESS_TOKEN="$GRADUS_ACCESS_TOKEN"
```

```bash
./scripts/verify.sh    # CI's formatting, analysis, tests and coverage floors
```

Backend setup, build flags, settings and deployment are in
[docs/INFRASTRUCTURE.md](docs/INFRASTRUCTURE.md).

## Documentation

Each document owns its subject once; nothing is repeated.

| File | Owns |
|---|---|
| [docs/PRODUCT.md](docs/PRODUCT.md) | Product behaviour and what is still undecided |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Packages, layers, security boundaries, limitations, threat model |
| [docs/API.md](docs/API.md) | Endpoints, wire shapes, error codes, versioning |
| [docs/INFRASTRUCTURE.md](docs/INFRASTRUCTURE.md) | Toolchain, checks, secrets, builds, environments, deployment |
| [AGENTS.md](AGENTS.md) | Coding rules for anyone writing code here, human or model |

## Limits

- **Not finished.** Registrar and Moodle import, projections and scale selection
  are not built. [docs/PRODUCT.md](docs/PRODUCT.md) has the full list.
- **Gradus has no transcript server.** NUmer manages GPA records and sync.
  Standalone transcripts live in the device's preferences.
- **Syllabus import uses the backend.** It sends extracted text to a model and
  temporarily caches the resulting draft in memory.
- **The grade scale is NU's**, and its cutoffs are faculty discretion, so a
  course may state its own and the letter would need correcting by hand.

It is a foundation, and it says so.

## License

[MIT](LICENSE)
