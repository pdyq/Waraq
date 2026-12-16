import { describe, expect, it } from "vitest";
import { isAllowed, normalisePath, upstreamPath } from "../src/allowlist";

describe("normalisePath", () => {
  it("strips the qf prefix", () => {
    expect(normalisePath("/qf/verses/by_key/2:255")).toBe("/verses/by_key/2:255");
  });

  it("keeps plain paths", () => {
    expect(normalisePath("/resources/sync")).toBe("/resources/sync");
  });
});

describe("isAllowed", () => {
  it("allows the endpoints the app uses", () => {
    expect(isAllowed("/qf/verses/by_key/2:255")).toBe(true);
    expect(isAllowed("/qf/verses/by_page/42")).toBe(true);
    expect(isAllowed("/qf/resources/sync")).toBe(true);
    expect(isAllowed("/qf/resources/snapshots/translations/131")).toBe(true);
    expect(isAllowed("/qf/resources/chapter_reciters")).toBe(true);
    expect(isAllowed("/qf/resources/translations")).toBe(true);
    expect(isAllowed("/qf/resources/tafsirs")).toBe(true);
    expect(isAllowed("/qf/chapter_recitations/7/1")).toBe(true);
    expect(isAllowed("/qf/chapters")).toBe(true);
    expect(isAllowed("/qf/chapters/2")).toBe(true);
    expect(isAllowed("/qf/tafsirs/169/by_ayah/2:285")).toBe(true);
    expect(isAllowed("/qf/tafsirs/169/by_chapter/2")).toBe(true);
  });

  it("rejects anything outside the allowlist", () => {
    expect(isAllowed("/qf/resources/articles/1")).toBe(false);
    expect(isAllowed("/qf/posts")).toBe(false);
    expect(isAllowed("/qf/verses/by_key/not-a-key")).toBe(false);
    expect(isAllowed("/qf/tafsirs/169/by_ayah/2:285/extra")).toBe(false);
    expect(isAllowed("/qf/resources/snapshots/translations/abc")).toBe(false);
    expect(isAllowed("/qf/../oauth2/token")).toBe(false);
    expect(isAllowed("/qf/")).toBe(false);
  });

  it("tolerates a trailing slash", () => {
    expect(isAllowed("/qf/chapters/")).toBe(true);
  });
});

describe("upstreamPath", () => {
  it("mounts under /content/api/v4", () => {
    expect(upstreamPath("/qf/verses/by_key/1:1")).toBe(
      "/content/api/v4/verses/by_key/1:1",
    );
  });
});
