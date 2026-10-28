import { readFileSync } from "fs";
import { describe, expect, it } from "vitest";
import { VERSION } from "../version";

describe("version", () => {
  it("matches package.json", () => {
    const pkg = JSON.parse(readFileSync(new URL("../../package.json", import.meta.url), "utf8"));
    expect(VERSION).toBe(pkg.version);
  });
});
