# Working in this repository

hl-crm-db: an open-source, self-hostable CRM database. One Docker image runs `api`, `mcp`, `worker` and `migrate`; Postgres is the only required dependency. Read `ROADMAP.md` for what exists and what is deliberately left out, and `CONTRIBUTING.md` for the contribution rules. This file says how to do a unit of work here.

## Layout

- `packages/server` (AGPL): the API (`src/api`, Hono), business logic (`src/core`), sign-in (`src/auth`), OAuth for MCP (`src/oauth`), MCP servers (`src/mcp`), the worker (`src/worker`), and SQL migrations (`migrations/NNN_name.sql`).
- `packages/web` (AGPL): Vite + React single-page app. Talks to the API over HTTP only; every record screen is built from workspace metadata at run time, so nothing may be hard-coded to a standard object.
- `packages/sdk`, `packages/cli`, `packs/` (MIT): the TypeScript SDK, the `crm` CLI, and example schema packs.
- `docs/decisions/`: numbered decision records (ADRs). `docs/compliance/controls.md`: each control, where it is implemented and which test proves it.

## Commands

```sh
pnpm install
sh scripts/init-env.sh --dev      # first time only: writes .env, enables the hlcrm_test database
docker compose up -d postgres     # tests use hlcrm_test on port 5433
pnpm build && pnpm lint && pnpm typecheck && pnpm test
pnpm check:licenses
pnpm --filter @hl-crm-db/server exec vitest run test/<file>.test.ts   # one server test file
pnpm --filter @hl-crm-db/web test:e2e                                 # browser tests (Playwright)
pnpm pack:npm                     # SDK and CLI tarballs in npm-packages/ (never npm pack: only pnpm rewrites workspace:*)
pnpm test:npm-packages            # installs those tarballs into an empty project and uses them, as CI does
```

The server tests wipe and rebuild the database they point at. Never set `TEST_DATABASE_URL` or `TEST_DB_HOST` to anything but a throwaway database.

## Rules the checks enforce

- **SQL lives in query modules** (`queries.ts` or `queries/` in each directory), one exported function per query, named for what it does. ESLint refuses a tagged template or `.unsafe()` anywhere else in the server (ADR 0012).
- **`.unsafe()` interpolates identifiers only**, through `quoteIdent()`. Every value is a bound parameter. Semgrep fails the build otherwise (`.semgrep.yml`).
- **Every new API route gets a case in `packages/server/test/cross-tenant.test.ts`.** A meta-test fails until it does.
- **Tests run as the restricted `hlcrm_app` role against real Postgres.** Do not mock the database, and do not work around row-level security in a test by using the migrator role.
- **The web UI ships permissively licensed dependencies only** (`pnpm check:licenses`).
- **Dependencies are pinned to exact versions**; GitHub Actions are pinned to commit SHAs and scanner images to versions.

## Rules the checks do not enforce

- A migration is a new numbered file. Never edit one that has merged. Every tenant table has forced row-level security.
- A change to behaviour updates its doc in `docs/` and, if it touches a control, the row in `docs/compliance/controls.md`. Docs describe what is built; say "not built" plainly instead of describing a plan as if it existed.
- A significant design choice gets an ADR in `docs/decisions/`, next number, in the form of the existing ones.
- Changes made through MCP are dry-run by default and need a confirmation token. Keep that for any new tool that changes data.
- No telemetry, no new required infrastructure (no Redis, broker or search service), no compliance claims. See "Deliberately not built" in `ROADMAP.md` before proposing any of these.
- The hosted service (`open-gtm/crm-hosted`) runs the published image unmodified. Anything it needs from the server is built here as a setting, an API route or an operator command.
- Never commit secrets, real customer data or production values, including in tests and fixtures.

## A unit of work

Work starts from a GitHub issue with acceptance criteria. If the issue is unclear or its criteria cannot be tested, say so on the issue instead of guessing.

1. Branch from `main`: `feat/…`, `fix/…`, `docs/…`, `deps/…` or `tests/…`.
2. Make the change with its tests and docs in the same pull request. Keep to the issue's scope; file a new issue for anything else you find.
3. Run build, lint, type-check and the tests for the packages you touched before pushing. All six CI jobs must pass; do not weaken a check, skip a test or add a scanner exception to get there. A scanner exception needs a dated reason and a person's approval.
4. Open a pull request that says what changed, how it was verified, and what was not verified. Link the issue with `Closes #N`.

Commit subjects follow the history: an area, a colon, then a plain sentence of what changed (`Workspace limits: ceilings per workspace that only the operator sets`). Subject and body only: no co-author trailers and no generated-by lines, in commits or pull requests.

## What needs a person

An agent may open a pull request for any of these, but must not merge it, and must label it `needs-owner`:

- `packages/server/migrations/`, `packages/server/src/auth/`, `src/oauth/`, `src/core/encryption.ts`, `src/core/access.ts`, `src/core/disposal.ts`, `src/core/erasure.ts`, `src/db/`
- `.github/`, `Dockerfile`, `docker-compose*.yml`, `deploy/`, scanner configuration and exceptions
- `LICENSE`, `CLA.md`, `SECURITY.md`, `docs/security/`, `docs/compliance/`
- A new runtime dependency, a new ADR, or a change to anything under "Deliberately not built"

Tagging a release is always done by a person, and so is publishing to npm (the SDK and CLI stay `private: true` until then).
