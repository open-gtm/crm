# hl-crm-db: the `crm` command-line tool

`crm` is the command-line client for [hl-crm-db](https://github.com/open-gtm/crm), an open-source headless CRM. It keeps a workspace's schema in a file you review and apply (schema-as-code), imports and exports CSV, installs schema packs, and manages keys, members, roles, webhooks and the audit log. It only talks to the REST API with your API key, so it can do exactly what that key can do. MIT licensed.

The npm package is named `hl-crm-db` (`crm` is taken on npm); the command it installs is `crm`. You need Node 24 or newer, and a running hl-crm-db server: see the [quick start](https://github.com/open-gtm/crm#quick-start-docker).

## Install

The CLI is not on the npm registry yet. Build the tarballs from a checkout of the repository (`pnpm install && pnpm pack:npm`), then install both of them in one command: the CLI depends on the SDK, which npm can't fetch from the registry yet.

```sh
npm install /path/to/hl-crm-db-sdk-0.2.0.tgz /path/to/hl-crm-db-0.2.0.tgz   # in a project: npx crm …
npm install --global /path/to/hl-crm-db-sdk-0.2.0.tgz /path/to/hl-crm-db-0.2.0.tgz   # or as a global crm command
```

## Quick tour

```sh
crm auth login --url https://crm.example.com     # prompts for the key, without echo
crm doctor                                       # config, connectivity, key, clock, versions, permissions

crm schema pull                                  # writes crm.schema.yaml
crm schema plan                                  # what would change; nothing is written
crm schema apply                                 # shows the plan, asks, applies in one transaction

crm data import contact people.csv --map "E-mail=email" --key email            # a dry run
crm data import contact people.csv --map "E-mail=email" --key email --apply
crm data export deal -o deals.csv

crm pack init my-pack && crm pack plan my-pack && crm pack install my-pack
```

For the Docker quick start on your own machine, log in with `--url http://localhost:8787` and the admin key. In CI, set `HLCRM_API_URL` and `HLCRM_API_KEY` instead of logging in, and pass `--json` for machine-readable output and `--no-input` (or `--yes`) so nothing waits for a prompt.

Every command has `--help`. The full guide, with the schema file format, exit codes, environment variables and where the config file is kept, is [docs/cli.md](https://github.com/open-gtm/crm/blob/main/docs/cli.md).
