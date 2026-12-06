import { type ChildProcess, spawn } from "node:child_process";
import os from "node:os";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";
import type { Options } from "@wdio/types";

const root = fileURLToPath(new URL(".", import.meta.url));
const exe = process.platform === "win32" ? ".exe" : "";
let tauriDriver: ChildProcess;

// The app is built before (`just ci-e2e`); tauri-driver drives it through WebKitWebDriver
// on Linux, Microsoft Edge WebDriver on Windows.
export const config: Options.Testrunner = {
  host: "127.0.0.1",
  port: 4444,
  logLevel: "warn",
  framework: "mocha",
  specs: ["./e2e/**/*.test.ts"],
  maxInstances: 1,
  capabilities: [
    {
      maxInstances: 1,
      "wdio:enforceWebDriverClassic": true,
      "tauri:options": { application: resolve(root, `src-tauri/target/debug/tauri-ci-sample${exe}`) },
    },
  ],
  reporters: ["spec"],
  mochaOpts: { timeout: 60000 },
  beforeSession: () => {
    tauriDriver = spawn(resolve(os.homedir(), ".cargo", "bin", `tauri-driver${exe}`), [], {
      stdio: [null, process.stdout, process.stderr],
    });
  },
  afterSession: () => {
    tauriDriver.kill();
  },
};
