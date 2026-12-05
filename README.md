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

The layout of a Tauri app: `package.json` and `package-lock.json` at the root, the Rust
crate in `src-tauri`, its migrations (if any) in `src-tauri/migrations`. And:

- `rust-toolchain.toml` (at the root or in `src-tauri`): the Rust version and its components.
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

## Actions

Steps a project's own job can use; none takes an input. Each runs after
`actions/checkout`.

| Action | What it does |
|---|---|
| `setup-linux` | The system packages a Tauri 2 app needs to build on Ubuntu 24.04. |
| `setup-rust` | `rustup toolchain install` in `src-tauri`, which installs what `rust-toolchain.toml` names and fails without one; then the build cache of `src-tauri`. |
| `setup-node` | Node 24 with the npm cache, then `npm ci`. |
| `setup-sqlx` | `sqlx-cli` at the version of `sqlx` in `src-tauri/Cargo.lock` (cached), then a database built from `src-tauri/migrations`, named by `DATABASE_URL` for the rest of the job. Nothing without a migrations folder. |

```yaml
    steps:
      - uses: actions/checkout@<sha> # vX
        with:
          persist-credentials: false
      - uses: phileggel/tauri-ci/actions/setup-linux@<sha> # vX.Y.Z
      - uses: phileggel/tauri-ci/actions/setup-rust@<sha> # vX.Y.Z
```

## This repository's own checks

On every pull request:

- `actionlint` (workflow syntax) and `zizmor` (workflow security);
- `sample`: the root of this repository is a minimal Tauri app (one window, one command,
  one table checked by sqlx at compile time), set up by the actions above, then built
  and tested;
- `audit`: the security audit, run on the sample app.

The sample app is also the reference for the layout a project provides.

## Plan

1. This repository and its own checks.
2. The security audit.
3. A sample Tauri app, and the install actions: Rust, Linux packages, Node, sqlx.
4. Quality, with its `Quality` check, then E2E.
5. The release: build without the signing key, then sign in a separate job.
