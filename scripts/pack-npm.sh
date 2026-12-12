#!/bin/sh
# Builds the SDK and the CLI and packs them into npm tarballs, ready to install elsewhere.
# Usage: sh scripts/pack-npm.sh [out-dir]   (default: npm-packages/, which git ignores)
# Install both tarballs in one command: the CLI depends on the SDK, which is not on the npm registry yet.
set -eu
cd "$(dirname "$0")/.."
out=${1:-npm-packages}
mkdir -p "$out"
out=$(cd "$out" && pwd)
rm -f "$out"/hl-crm-db-*.tgz

pnpm --filter @hl-crm-db/sdk build
pnpm --filter hl-crm-db build
(cd packages/sdk && pnpm pack --pack-destination "$out" >/dev/null)
(cd packages/cli && pnpm pack --pack-destination "$out" >/dev/null)

sdk=$(ls "$out"/hl-crm-db-sdk-*.tgz)
cli=$(ls "$out"/hl-crm-db-[0-9]*.tgz)
echo "Packed:"
ls -l "$sdk" "$cli" | awk '{print "  " $5 " bytes  " $NF}'
echo
echo "Install both in another project (one command, so the CLI finds the SDK):"
echo "  npm install $sdk $cli"
