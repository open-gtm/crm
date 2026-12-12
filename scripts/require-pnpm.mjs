// Runs before `pack` and `publish` in packages/sdk and packages/cli. Only pnpm rewrites the
// `workspace:*` dependency on @hl-crm-db/sdk to a real version: a tarball made by npm would ask for
// "workspace:*" and could not be installed. Use `pnpm pack:npm` from the repository root.
const agent = process.env.npm_config_user_agent ?? "";
if (!agent.startsWith("pnpm/")) {
  console.error(
    "Pack and publish these packages with pnpm, not npm: only pnpm replaces the workspace:* dependency " +
      "with a version. From the repository root: pnpm pack:npm",
  );
  process.exit(1);
}
