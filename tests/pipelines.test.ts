// The trigger (Terraform) and the build config (YAML) are written in different
// files and languages; these checks keep them from drifting apart.
import { readFileSync } from "node:fs";
import { parse } from "yaml";
import { describe, expect, it } from "vitest";

const triggerHcl = readFileSync("modules/team-trigger/main.tf", "utf8");
const substitutionsBlock = triggerHcl.match(/substitutions = \{([\s\S]*?)\}/)?.[1] ?? "";
const providedByTrigger = new Set([...substitutionsBlock.matchAll(/(_[A-Z_]+)\s*=/g)].map((m) => m[1]));

const teamTests = readFileSync("pipelines/team-tests.yaml", "utf8");
const usedByBuild = new Set([...teamTests.matchAll(/\$\{(_[A-Z_]+)\}/g)].map((m) => m[1]));

const schema = JSON.parse(readFileSync("contracts/staging-event.avsc", "utf8"));
const eventTypes: string[] = schema.fields.find((f: { name: string }) => f.name === "event_type").type.symbols;

describe("team trigger ↔ team-tests.yaml", () => {
  it("both files are valid YAML", () => {
    expect(() => parse(teamTests)).not.toThrow();
    expect(() => parse(readFileSync("pipelines/deploy-staging.yaml", "utf8"))).not.toThrow();
  });

  it("every substitution the build uses is provided by the trigger", () => {
    const missing = [...usedByBuild].filter((v) => !providedByTrigger.has(v));
    expect(missing).toEqual([]);
  });

  it("every substitution the trigger sends is used by the build", () => {
    const unused = [...providedByTrigger].filter((v) => !usedByBuild.has(v));
    expect(unused).toEqual([]);
  });

  it("the build handles every event type in the contract", () => {
    for (const type of eventTypes) expect(teamTests).toContain(type);
  });

  it("builds run with a user-managed service account, so logs must not go to the default bucket", () => {
    for (const file of ["pipelines/team-tests.yaml", "pipelines/deploy-staging.yaml"]) {
      expect(parse(readFileSync(file, "utf8")).options.logging).toBe("CLOUD_LOGGING_ONLY");
    }
  });
});
