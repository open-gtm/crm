#!/bin/sh
# Installs the packed SDK and CLI into an empty project the way a new user would (npm, no workspace links)
# and uses them: catches a file missing from `files`, an undeclared dependency or a broken `bin` before a release.
# Usage: sh scripts/smoke-npm.sh   (needs network access to the npm registry for commander and yaml)
set -eu
cd "$(dirname "$0")/.."
root=$(pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

sh scripts/pack-npm.sh "$tmp/tarballs" >/dev/null
sdk=$(ls "$tmp"/tarballs/hl-crm-db-sdk-*.tgz)
cli=$(ls "$tmp"/tarballs/hl-crm-db-[0-9]*.tgz)

echo "== tarball contents"
for t in "$sdk" "$cli"; do
  list=$(tar -tzf "$t")
  for f in package/package.json package/README.md package/LICENSE; do
    echo "$list" | grep -qx "$f" || fail "$(basename "$t") is missing $f"
  done
  if echo "$list" | grep -E '\.(test|spec)\.|/test/|/src/|\.env|tsbuildinfo' >/dev/null; then
    fail "$(basename "$t") ships files it should not: $(echo "$list" | grep -E '\.(test|spec)\.|/test/|/src/|\.env|tsbuildinfo' | head -3)"
  fi
  if tar -xzOf "$t" package/package.json | grep -q '"workspace:'; then fail "$(basename "$t") still has a workspace: dependency"; fi
  echo "  ok  $(basename "$t") ($(echo "$list" | wc -l | tr -d ' ') files)"
done
tar -tzf "$cli" | grep -qx package/templates/pack/pack.yaml || fail "the CLI tarball is missing its pack templates"

echo "== install into an empty project"
# Run as `pnpm test:npm-packages`, pnpm's own npm_config_* settings would leak into npm: start clean.
for v in $(env | sed -n 's/^\(npm_config_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$v"; done
mkdir "$tmp/consumer"
cd "$tmp/consumer"
export npm_config_cache="$tmp/npm-cache" npm_config_audit=false npm_config_fund=false npm_config_update_notifier=false
npm init -y >/dev/null
npm pkg set type=module
npm install --no-package-lock "$sdk" "$cli" >/dev/null || fail "npm install of the tarballs failed"

echo "== CLI"
version=$(node -p 'require("./node_modules/hl-crm-db/package.json").version')
[ "$(./node_modules/.bin/crm --version 2>&1)" = "$version" ] || fail "crm --version does not print $version"
./node_modules/.bin/crm --help | grep -q 'schema' || fail "crm --help does not list its commands"
./node_modules/.bin/crm pack init my-pack >/dev/null || fail "crm pack init failed (templates missing?)"
./node_modules/.bin/crm pack validate my-pack >/dev/null || fail "crm pack validate rejected the pack crm pack init wrote"
set +e
HLCRM_CONFIG_DIR="$tmp/crm-config" ./node_modules/.bin/crm --no-input data list contact >/dev/null 2>&1
code=$?
set -e
[ "$code" -eq 3 ] || fail "crm without a login should exit 3 (not logged in), got $code"
echo "  ok  --version, --help, pack init and validate, not-logged-in error"

echo "== SDK: ESM, CommonJS and types"
cat > esm.mjs <<'EOF'
import { HlCrmClient, HlCrmError, newIdempotencyKey } from "@hl-crm-db/sdk";
if (typeof HlCrmClient !== "function" || typeof HlCrmError !== "function") throw new Error("missing exports");
if (!/^[0-9a-f-]{36}$/.test(newIdempotencyKey())) throw new Error("newIdempotencyKey");
let refused = false;
try { new HlCrmClient({ baseUrl: "http://crm.example.com", apiKey: "k" }); } catch { refused = true; }
if (!refused) throw new Error("plain http to a remote host was accepted");
EOF
node esm.mjs || fail "SDK ESM import"
echo 'const s = require("@hl-crm-db/sdk"); if (typeof s.HlCrmClient !== "function") process.exit(1);' > cjs.cjs
node cjs.cjs || fail "SDK require() from CommonJS"
cat > types.ts <<'EOF'
import { HlCrmClient, type Page, type QueryRequest, type RecordData } from "@hl-crm-db/sdk";
const client = new HlCrmClient({ baseUrl: "https://crm.example.com", apiKey: "k" });
const request: QueryRequest = { object: "contact" };
const page: Promise<Page<RecordData>> = client.query(request);
void page;
EOF
echo '{"compilerOptions":{"module":"nodenext","moduleResolution":"nodenext","strict":true,"noEmit":true,"skipLibCheck":false,"types":[]},"files":["types.ts"]}' > tsconfig.json
node "$root/node_modules/typescript/bin/tsc" -p . || fail "the SDK's type declarations do not type-check in a consumer"
echo "  ok  import, require and types"

echo "npm packages: all checks passed ($version)"
