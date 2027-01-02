# The ci-* recipes are the contract with tauri-ci's workflows: each project writes its
# own, usually by calling recipes it already has.

# Frontend job (Node only): types, lint, tests, build.
ci-frontend:
    npm run build

# Backend job (Rust, Linux packages, DATABASE_URL on a database built from the migrations).
[working-directory: 'src-tauri']
ci-backend:
    cargo fmt --check
    cargo clippy --locked --all-targets -- -D warnings
    cargo sqlx prepare --check

# E2E job on Linux (Rust, Node, the database, WebKitWebDriver, Xvfb, tauri-driver): build
# the app, then drive its real window on a virtual display. Files to keep go in e2e-output/.
[linux]
ci-e2e:
    npx tauri build --debug --no-bundle
    env -u WAYLAND_DISPLAY GDK_BACKEND=x11 dbus-run-session -- xvfb-run --auto-servernum npm run test:e2e

# E2E job on Windows (Rust, Node, SQLX_OFFLINE, Edge WebDriver on PATH, tauri-driver): the
# same, in the runner's own session. tauri.e2e.conf.json opens WebView2's debugging port,
# which Edge WebDriver needs: Tauri's own browser arguments replace the ones it would pass.
# Never in the release build.
[windows]
ci-e2e:
    npx tauri build --debug --no-bundle --config src-tauri/tauri.e2e.conf.json
    npm run test:e2e

# Coverage job (the Backend job's set-up, and cargo-llvm-cov): the tests under coverage.
[working-directory: 'src-tauri']
ci-coverage:
    mkdir -p ../coverage/backend
    cargo llvm-cov --locked --lcov --output-path ../coverage/backend/lcov.info

# Build (windows) job, after the app is built: what only Windows can run. Here, the Rust
# tests; a project puts its Windows-only tests here.
[working-directory: 'src-tauri']
ci-windows:
    cargo test --locked
