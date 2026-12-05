# tauri-ci

Shared CI for Tauri + React apps: reusable workflows and composite actions that a
project calls by tag, in place of its own copy.

```yaml
jobs:
  security-audit:
    uses: phileggel/tauri-ci/.github/workflows/security-audit.yml@<sha> # vX.Y.Z
```

## What is shared, and what is not

- **Shared:** installing the toolchains, the quality checks, E2E, the security audit and
  the release. Their values are the same for every project: Node, Rust coverage tool,
  E2E image, `npm audit` level, release signing.
- **Not shared:** a check only one project needs stays in that project, as its own job
  next to the shared ones.
- **Not here:** any AI review. This repository knows no agent tooling; a project that
  has some runs it in its own workflow.

## What a project provides

- `rust-toolchain.toml`: the Rust version and its components.
- `justfile`: the `ci-*` recipes the workflows run.
- Branch rules that require the shared check, named `Quality`.

## Versions

A change ships as a tag `vX.Y.Z`. A project pins the tag's commit and moves one project
at a time. Dependabot keeps the actions used here up to date, once for every project.

## Workflows

### `security-audit.yml`

`npm audit --audit-level=moderate --omit=dev` on the root `package-lock.json`, and
`cargo audit` (0.23.0) in `src-tauri`, which reads `src-tauri/.cargo/audit.toml` if there
is one. The job fails if either fails; the outputs `npm` and `cargo` say which. The
project keeps the trigger, and anything it does on failure as its own job:

```yaml
name: Security audit
on:
  schedule:
    - cron: "0 8 * * 1"
  workflow_dispatch:
permissions: {}
jobs:
  audit:
    uses: phileggel/tauri-ci/.github/workflows/security-audit.yml@<sha> # vX.Y.Z
    permissions:
      contents: read
```

## This repository's own checks

`actionlint` (workflow syntax) and `zizmor` (workflow security) run on every pull
request.

## Plan

1. This repository and its own checks.
2. The security audit.
3. A sample Tauri app, and the install actions: Rust, Linux packages, Node, sqlx.
4. Quality, with its `Quality` check, then E2E.
5. The release: build without the signing key, then sign in a separate job.
