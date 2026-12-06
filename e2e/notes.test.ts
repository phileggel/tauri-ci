import { mkdirSync } from "node:fs";
import { $, browser, expect } from "@wdio/globals";

describe("the sample app", () => {
  it("shows the notes of a new database: none", async () => {
    const count = $('[data-testid="count"]');
    await expect(count).toHaveText("0 notes", { wait: 20000 });
    // The screen screens.yml compares with main's.
    mkdirSync("e2e-output", { recursive: true });
    await browser.saveScreenshot("e2e-output/notes.png");
  });
});
