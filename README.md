# tauri-ci

Shared CI for Tauri + React apps: reusable workflows and composite actions that a
project calls by the commit of a version tag, in place of its own copy.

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

- `rust-toolchain.toml` (at the root or in `src-tauri`): the Rust version and its
  components, `llvm-tools-preview` included for the coverage.
- `justfile`: the `ci-*` recipes the workflows run, each calling what the project already
  has. The sample app's `justfile` is the reference.

  | Recipe | Run by | Holds |
  |---|---|---|
  | `ci-frontend` | Frontend job: Node 24, `npm ci` done | types, lint, frontend tests and their coverage, build |
  | `ci-backend` | Backend job: Rust, Linux packages, `DATABASE_URL` on a database built from the migrations | fmt, clippy, `sqlx prepare --check`, the project's own static checks |
  | `ci-coverage` | Coverage job, next to the Backend job: the same set-up, `cargo-llvm-cov` installed; nothing `ci-backend` made is there | the Rust tests under `cargo llvm-cov`, and the project's threshold if any |
  | `ci-<platform>` (optional: `ci-windows`, `ci-linux`, `ci-macos`) | Build job of that platform, after the app is built: Rust, Node, `SQLX_OFFLINE` | what only that platform can run, such as tests of Windows-only code |
  | `ci-e2e` | E2E job of each platform. Linux: Rust, Node, the database, WebKitWebDriver, Xvfb, `tauri-driver` 2.2.0. Windows: Rust, Node, `SQLX_OFFLINE`, the Microsoft Edge WebDriver of the WebView2 runtime on `PATH`, `tauri-driver` 2.2.0 | the app built (`tauri build --debug --no-bundle`), then its scenarios (under a virtual display on Linux); files to keep written to `e2e-output/`. A project on both platforms writes one recipe per OS (`[linux]`, `[windows]`). On Windows, the E2E build adds `--remote-debugging-port=0` to the window's `additionalBrowserArgs`, after Tauri's defaults, in a config of its own (`--config`), never in the release: without it, Edge WebDriver cannot open a session ("DevToolsActivePort file doesn't exist"). The sample's `src-tauri/tauri.e2e.conf.json` is the reference |

- Branch rules that require the shared check. The caller names its job `quality`, so the
  check is `quality / Quality`: the release looks for that name on the tagged commit.
- With migrations: the `.sqlx` folder committed, which `ci-backend`'s
  `cargo sqlx prepare --check` keeps true. The release compiles from it (`SQLX_OFFLINE`).
- To release: a `release` environment whose deployment rule admits the version tags only,
  holding `TAURI_SIGNING_PRIVATE_KEY` and `TAURI_SIGNING_PRIVATE_KEY_PASSWORD`, and a
  ruleset protecting those tags.
- Optional, for an app that shows what an update changes: the version's summary, one file
  per language, `release-summary/<version>/<language>.txt` (`release-summary/1.2.3/fr.txt`,
  `release-summary/1.2.3/en.txt`), in the commit the version is tagged on. The release puts
  it in `latest.json` (below).
- Every call to this repository written `@<full SHA> # vX.Y.Z`, all at the same version,
  and a Dependabot `github-actions` entry on `/` in `.github/dependabot.yml`. That entry
  is how a project learns of a new version (below).

## Versions

A change ships as a tag `vX.Y.Z`. A project pins the tag's commit and moves one project
at a time. Dependabot keeps the actions used here up to date, once for every project.
It does not read the tool versions they pin (`cargo-audit`, `just`, `tauri-driver`…):
`tool-versions.yml` checks those each week, below.

A project learns of a new version from its own Dependabot. Its `github-actions` entry
reads each `uses: phileggel/tauri-ci/...@<sha> # vX.Y.Z` line like any action's: when a
newer `vX.Y.Z` tag exists, it opens a pull request that moves the SHA and the comment
together, and the project's CI on that pull request runs the new version. The SHA to
write by hand is the tag's commit:

```sh
git ls-remote --tags https://github.com/phileggel/tauri-ci 'vX.Y.Z^{}'
```

## Workflows

### `quality.yml`

One check, `Quality`, sums up the jobs of a pull request: the branch rules require it
alone.

| Job | What it runs | When |
|---|---|---|
| `Changes` | reads what the pull request changed | always |
| `Frontend` | `setup-node`, `just ci-frontend` | the code changed |
| `Backend` | `setup-linux`, `setup-rust`, `setup-sqlx`, `just ci-backend` | the code changed |
| `Coverage` | `setup-linux`, `setup-rust`, `setup-sqlx`, `cargo-llvm-cov`, `just ci-coverage` | the code changed |
| `E2E (<platform>)` | `tauri-driver` and the platform's WebDriver, `just ci-e2e` | the code changed, once per platform of `e2e-platforms`; on a pull request, Linux alone |
| `Build (<platform>)` | `tauri build --no-bundle`, then `just ci-<platform>` if the project has that recipe | the code changed, once per platform of `platforms`; on a pull request, Linux alone |
| `audit` | `security-audit.yml` | a lockfile changed |
| `Quality` | passes only when every job that had to run did | always |

The code is everything but documents: `*.md` at any depth and `docs/`. A pull request that
changes only documents runs `Changes` and `Quality` alone, in about a minute. A push and a
tag always count as a change to the code.

A pull request runs `E2E` and `Build` on Linux alone, when the input names it: the Windows
jobs are the longest. The run of `main` after the merge runs every platform named, and the
release requires that run green. So a problem that only Windows or macOS has shows after
the merge, and must be fixed on `main` before a release. To run every platform before the
merge, for a change that may break one, start the caller's workflow by hand on the branch
(`gh workflow run quality.yml --ref <branch>`): the caller needs the `workflow_dispatch`
trigger.

`E2E` runs once per platform of the `e2e-platforms` input: `linux` by default,
`linux, windows`, or empty for none. Each job keeps `e2e-output/` as the artifact
`e2e-output-<platform>` for 14 days, pass or fail, with the runner image named in
`runner-image.txt` for `screens.yml`.

`Build` runs once per platform of the `platforms` input, in the release's format
(`windows, linux`), on the release's runners and with `SQLX_OFFLINE`: the run fails where
the version tag would. It uses the project's release profile except `lto`, which is
off here whatever `Cargo.toml` says: LTO takes minutes at every build and no cache avoids
it. The release keeps the project's value. On macOS, it compiles for Apple silicon and Intel,
in `src-tauri/target/universal-apple-darwin/`. A program the project bundles
(`externalBin`) must then exist as `<name>-universal-apple-darwin`. Without the input, there
is no `Build` job. A project that needs both the scenarios and the build on one platform
names it in both inputs.

`audit` runs on a pull request that changes `package-lock.json` or `src-tauri/Cargo.lock`,
with the weekly audit's values: the whole lockfile is audited before the pull request
merges. `Frontend` and `Coverage` upload their coverage to Codecov when the caller passes
`CODECOV_TOKEN`.

The caller keeps its trigger, its concurrency and its own jobs:

```yaml
name: Quality
on:
  pull_request:
  push:
    branches: [main]
  workflow_dispatch: # every platform, on a branch, before its merge
concurrency:
  group: quality-${{ github.ref }}
  # A pull request's older run gives way to its newer push; a run of main is never
  # cancelled, since the release requires `quality / Quality` green on the tagged commit.
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}
permissions: {}
jobs:
  quality:
    uses: phileggel/tauri-ci/.github/workflows/quality.yml@<sha> # vX.Y.Z
    permissions:
      contents: read
    with:
      platforms: windows # the release's platforms
      e2e-platforms: windows # where the scenarios run
    secrets:
      CODECOV_TOKEN: ${{ secrets.CODECOV_TOKEN }}
```

### `release.yml`

On a version tag (`v1.2.3`, or a prefixed one such as `sample-v1.2.3`):

1. `Verify the tag`: on `main`; `quality / Quality` green on its commit (waits up to 35
   minutes for it); its version that of `Cargo.toml`, `Cargo.lock`, `package.json`,
   `package-lock.json` and `tauri.conf.json` (when that file names one). It reads the
   version's summary, if `release-summary/<version>` exists: the job fails on a file not
   named `<language>.txt`, not UTF-8 or blank.
2. `Build (<platform>)`, for each platform the caller names: the bundles, built without
   the signing key, with `SQLX_OFFLINE`, and without any cache: what ships is compiled
   from the tagged sources and the lockfiles alone.

   | Platform | Runner | Update files (`latest.json` keys) | Also attached |
   |---|---|---|---|
   | `windows` | `windows-2025` | NSIS `*-setup.exe` (`windows-x86_64-nsis`, `windows-x86_64`) | |
   | `linux` | `ubuntu-24.04` | `*.AppImage` (`linux-x86_64-appimage`, `linux-x86_64`), `*.deb` (`linux-x86_64-deb`) | |
   | `macos` | `macos-15`, one universal app for Apple silicon and Intel | `*.app.tar.gz` (`darwin-aarch64-app`, `darwin-aarch64`, `darwin-x86_64-app`, `darwin-x86_64`) | `*.dmg` |

3. `Signed draft release`, in the caller's `release` environment: signs each update file
   with the version it is for (`tauri signer sign`, from the lockfile, no install script
   run), writes `latest.json` for the updater, and drafts the release with every file.
   `latest.json` has one entry per format, `<target>-<format>`, which the updater reads
   first by the format the app was installed from, and `<target>` for the platform's
   main format. The job fails if an entry, its signature or its file is missing. The
   draft is titled `<productName> v<version>`, the app's name from `tauri.conf.json`
   (the repository's name without one). The owner writes the notes and publishes it.

   With a summary, `latest.json` has one more field, `summary`, one text per language:
   `{"fr": "…", "en": "…"}`, each as its file has it (line breaks kept, the blank end
   removed). The updater ignores the field; the app reads it in the manifest the updater
   plugin hands it (`rawJson`). The summary is fixed at the tag: the draft's notes show it
   under "Notes pending.", and changing it takes a new version. A version without a
   summary gets `version`, `pub_date` and `platforms` alone, as before.

Installers carry no publisher's signature for Windows or macOS: the updater's signature is
Tauri's own. The macOS app has an ad hoc signature, which names no publisher and needs no
Apple account: macOS blocks the downloaded app at its first launch, until the user allows it
in System Settings > Privacy & Security.

The platforms are the project's choice, its only input:

```yaml
name: Release
on:
  push:
    tags: ["v*"]
permissions: {}
concurrency:
  group: release-${{ github.ref }}
  cancel-in-progress: false
jobs:
  release:
    uses: phileggel/tauri-ci/.github/workflows/release.yml@<sha> # vX.Y.Z
    permissions:
      contents: write
      checks: read
    with:
      platforms: windows,linux
    secrets:
      TAURI_SIGNING_PRIVATE_KEY: ${{ secrets.TAURI_SIGNING_PRIVATE_KEY }}
      TAURI_SIGNING_PRIVATE_KEY_PASSWORD: ${{ secrets.TAURI_SIGNING_PRIVATE_KEY_PASSWORD }}
```

### `security-audit.yml`

On the root `package-lock.json`, `npm audit --audit-level=moderate --omit=dev` for what
ships, and `npm audit --audit-level=critical` for everything, the tools that build the app
included; and `cargo audit` (0.23.0) in `src-tauri`, which reads `src-tauri/.cargo/audit.toml` if there
is one. The job fails if one of them fails; the outputs `npm` (both npm commands) and
`cargo` say which. An npm advisory cannot be accepted: the project moves to a fixed
version, with `overrides` in `package.json` when another package asks for the old one. The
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

### `screens.yml`

Optional. On a pull request, compares each PNG the E2E scenarios wrote under
`e2e-output/` with the same file in main's last green run of the caller's workflow,
platform by platform (a pull request captures Linux's alone): the share of pixels whose
difference passes 3 %. The job fails when a screen differs beyond the `threshold` input (in
percent), or is no longer captured, and the pull request does not announce it. A new screen
is listed and passes.

A pull request announces the screens it means to change in its description, on a line that
starts with `Screens:`, with the paths under `e2e-output/` separated by commas:

```
Screens: screens/patients.png, screens/funds.png
```

After an edit of the description, run the `Screens` job again: it reads the description as it
is then. An announced screen that did not move is reported, without failing. The check proves
that a change was announced, not that it is the right one.

One comment on the pull request, edited on each run, lists the screens and links the
artifacts. A read-only token (a fork, Dependabot) leaves the job summary only, without
failing. The report also says when the runner image changed since the baseline, since
every screen may move with it: run the E2E job of main's last run again to renew the
baseline. Without a green run on main, or once its artifacts have
expired (14 days), there is nothing to compare, and the report says so.

It runs none of the project's code: it reads the artifacts. That is why it is a workflow
of its own, which only the projects that want it call, after `quality`, granting the two
permissions it needs. Its check, `screens / Screens`, is one more check for the branch rules
to require:

```yaml
jobs:
  screens:
    needs: quality
    uses: phileggel/tauri-ci/.github/workflows/screens.yml@<sha> # vX.Y.Z
    permissions:
      actions: read # the E2E artifacts of this run and of main's
      pull-requests: write # the comment
    with:
      threshold: "0.3"
```

## Actions

Steps a project's own job can use; none takes an input. Each runs after
`actions/checkout`. The workflows here call them as `$/actions/<name>`: the action of the
same commit as the workflow, so a tag's workflows always run that tag's actions.

| Action | What it does |
|---|---|
| `setup-linux` | The system packages a Tauri 2 app needs to build on Ubuntu 24.04. |
| `setup-rust` | `rustup toolchain install` in `src-tauri`, which installs what `rust-toolchain.toml` names and fails without one; then the build cache of `src-tauri`, restored on every run and saved by the runs of `main` only. |
| `setup-node` | Node 24 with the npm cache, then `npm ci`. |
| `setup-just` | `just` 1.60.0. |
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
- `audit`: the security audit, run on the sample app;
- `quality`: the quality workflow, run on the sample app. The root of this repository is
  a minimal Tauri app (one window, one command, one table checked by sqlx at compile
  time): its `ci-*` recipes build it and test it through every action above, on Linux,
  and on Windows once on `main`. A change to what runs on Windows is tested before its
  merge by hand: `gh workflow run ci.yml --ref <branch>`;
- `screens`: the screen comparison, run on the sample app's one screen.

A `sample-v*` tag on `main` runs the release workflow on the sample app, for the three
platforms, signed with the sample's own updater key, up to a draft release.

Each Monday, `tool-versions.yml` compares every tool version pinned here
(`tool: name@x.y.z`, `cargo install --version`, zizmor, actionlint) with the newest
release at least 7 days old. One issue lists the pins behind: the workflow updates it while some are,
and closes it once none is. It reads crates.io for the crates and GitHub for actionlint.

The sample app is also the reference for the layout a project provides.
