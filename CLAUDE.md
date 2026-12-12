# tauri-ci

The shared CI of phileggel's Tauri + React apps: reusable workflows and composite actions a
project calls by commit, in place of its own copy. `README.md` says what each piece does and
what a project provides (the contract).

## What belongs here

- What every project's CI does the same way: install, quality, E2E, security audit, release.
- Nothing that knows agent tooling (daneel, reviewers, AI review): a project runs those in
  its own workflows. A project can take this repository without any of them.
- Nothing that serves one project only: a check one project needs stays in that project, as
  a job next to the shared workflow.
- A value is aligned for every project, not an input. An input exists only where projects
  truly differ (today: the platforms of the release, of the builds and of E2E, the paths
  that count as documents, and the screens' threshold); only the owner adds one.
- The sample app at the root is the reference layout and the test of every workflow and
  action. It stays minimal: one window, one command, one table, one scenario.

## How a piece is written

- Every action is pinned by its full commit SHA, with the tag as a comment. Every tool is
  installed at an explicit version.
- A workflow calls this repository's actions and workflows as `$/actions/<name>` and
  `$/.github/workflows/<file>`: the same commit as the caller. Never `./`, and never
  `phileggel/tauri-ci/...@` from inside this repository.
- `permissions: {}` at the top; each job gets the least it needs, with a comment where the
  reason is not obvious. `actions/checkout` with `persist-credentials: false`. A secret
  never reaches a step that runs the project's code or dependencies.
- A composite action takes no input, and its `run` steps say `shell: bash`.
- Before a commit: `actionlint` (1.7.12, `.github/actionlint.yaml`) exits 0, and
  `zizmor --persona auditor .` (1.33.1) reports nothing. An exception is a config line or an
  inline ignore, with its reason next to it.
- A change to the contract (the `ci-*` recipes, the layout, a check's name, the release
  environment) updates `README.md` in the same pull request and says what a project must do.
- Docs follow plain language: one term per thing, a sentence understood on first reading.
- Commits: `type: description`, conventional types.

## Checks and versions

- Every change is a pull request. `main` requires `actionlint`, `zizmor`,
  `audit / Audit` and `quality / Quality`.
- A change to `release.yml` is tested end to end before its version is tagged: a
  `sample-v<version>` tag on `main` (the sample's version files moved to match) drafts a
  signed release of the sample app.
- A version is a tag `vX.Y.Z` on `main`, cut on the owner's word. Projects pin its commit
  with `# vX.Y.Z` and move one at a time.

## What the agent does, and what it never does

The owner's decision of 2026-12-05:

- It merges a pull request (squash, branch deleted) once the four required checks are
  green, without asking.
- It pushes a `sample-v*` tag on `main` to test the release: a test, not a version.
- It pushes a version tag `vX.Y.Z` (annotated, on `main`) only after the owner's "ok" in
  the conversation.
- It never pushes `main`, never force-pushes, never publishes a release (it leaves drafts),
  and never changes the repository's settings (rulesets, environments, secrets, keys). For
  a setting it writes a script the owner reads and runs.
