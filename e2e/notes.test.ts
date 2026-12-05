import { $, expect } from "@wdio/globals";

describe("the sample app", () => {
  it("shows the notes of a new database: none", async () => {
    const count = $('[data-testid="count"]');
    await expect(count).toHaveText("0 notes", { wait: 20000 });
  });
});
