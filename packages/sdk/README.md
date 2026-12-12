# @hl-crm-db/sdk

A small, typed client for the [hl-crm-db](https://github.com/open-gtm/crm) REST API. It has no dependencies and uses the platform's `fetch`, so it runs in Node 24 or newer and in browsers. The `crm` CLI and the hl-crm-db MCP servers are built on it. MIT licensed.

You need a running hl-crm-db server and an API key: see the [quick start](https://github.com/open-gtm/crm#quick-start-docker).

## Install

The SDK is not on the npm registry yet. Build the tarballs from a checkout of the repository (`pnpm install && pnpm pack:npm`), then, in your project:

```sh
npm install /path/to/hl-crm-db-sdk-0.2.0.tgz
```

## Use

```ts
import { HlCrmClient, HlCrmError } from "@hl-crm-db/sdk";

const crm = new HlCrmClient({ baseUrl: "https://crm.example.com", apiKey: process.env.HLCRM_API_KEY! });

const { data: account } = await crm.post<{ data: { id: string } }>("/v1/objects/account/records",
  { name: "Acme", domain: "acme.com" });

await crm.post("/v1/objects/contact/records/upsert",
  { key: "email", values: { email: "jane@acme.com", job_title: "CTO", account: account.id } });

const page = await crm.query({ object: "contact", where: { path: ["account", "domain"], op: "eq", value: "acme.com" } });
console.log(page.data, page.next_cursor);

const board = await crm.aggregate({ object: "deal", group_by: [{ field: "stage" }], measures: [{ op: "sum", field: "amount" }] });

try {
  await crm.get("/v1/objects/contact/records/con_missing");
} catch (e) {
  if (e instanceof HlCrmError) console.log(e.status, e.code, e.message, e.requestId);
  else throw e;
}
```

- `get`, `post`, `patch`, `put`, `delete` and `request` call any route under `/v1` and return its parsed JSON. `query`, `aggregate`, `listViews`, `listFiles`, `uploadFile` and `downloadFile` are typed shortcuts. The API's OpenAPI document, `GET /v1/openapi.json`, describes every route and your workspace's own objects.
- Writes send an `Idempotency-Key` (a new one each call unless you pass `idempotencyKey`), so a retried write is replayed by the server, not repeated. Pass `ifMatch: <version>` to a `patch` to get a 412 instead of overwriting a newer change.

## Errors

- An answer from the API that is not a success throws `HlCrmError`: `status`, `code` (such as `not_found`, `conflict`, `unauthenticated`), `message`, `details`, `requestId`, and `retryAfter` (seconds) on a 429 or 503.
- If the server can't be reached, the platform's `fetch` error is thrown as it is (in Node, a `TypeError: fetch failed` with the reason in `cause`). A request that takes longer than `timeoutMs` (default 30 seconds) is aborted with a `TimeoutError`.
- Programming mistakes throw a plain `Error` before anything is sent: a path with `.` or `..` segments or one that leaves the API, or a plain `http://` URL to a host other than localhost.

## Security

- `baseUrl` must use `https://`. Plain `http://` is accepted for `localhost`, `127.0.0.1` and `[::1]`, or with `allowInsecureHttp: true` for a private network you control: the key crosses the network unencrypted.
- Redirects are never followed, so the key can't be sent on to another host.
- An API key can do everything its member's role allows. In a browser, prefer the web UI's own session sign-in to shipping a key to the page.
