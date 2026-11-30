// End-to-end with the real Nx CLI on workspace/: a changed file goes in,
// the events that would be published come out.
import { execFileSync } from "node:child_process";
import { readFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { beforeAll, describe, expect, it } from "vitest";
import { buildEvents, type ProjectGraph } from "../scripts/affected-events";

const env = { ...process.env, NX_DAEMON: "false", NX_NO_CLOUD: "true", NX_TUI: "false" };
const nx = (...args: string[]) =>
  execFileSync("npx", ["nx", ...args], { env, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });

let graph: ProjectGraph;

beforeAll(() => {
  const file = join(mkdtempSync(join(tmpdir(), "nx-graph-")), "graph.json");
  nx("graph", `--file=${file}`);
  graph = JSON.parse(readFileSync(file, "utf8")).graph;
});

const affectedBy = (file: string): string[] =>
  JSON.parse(nx("show", "projects", "--affected", `--files=${file}`, "--json"));

const teamsTriggeredBy = (file: string) =>
  buildEvents({ affected: affectedBy(file), graph, sha: "test" }).map((e) => `${e.event_type}:${e.team}`);

describe("nx affected → events", () => {
  it("a change inside one app triggers only that team", () => {
    expect(teamsTriggeredBy("workspace/apps/catalog/src/index.ts")).toEqual(["DEPLOY_COMPLETED:catalog"]);
  });

  it("a change in the shared UI lib triggers the two teams that use it, not payments", () => {
    expect(teamsTriggeredBy("workspace/libs/shared-ui/src/index.ts")).toEqual([
      "DEPLOY_COMPLETED:catalog",
      "DEPLOY_COMPLETED:checkout",
    ]);
  });

  it("a change in the payments contract triggers contract checks on both sides", () => {
    expect(teamsTriggeredBy("workspace/libs/payments-contract/src/index.ts")).toEqual([
      "DEPLOY_COMPLETED:checkout",
      "CONTRACT_CHANGED:checkout",
      "DEPLOY_COMPLETED:payments",
      "CONTRACT_CHANGED:payments",
    ]);
  });

  it("a change outside the workspace triggers nobody", () => {
    expect(teamsTriggeredBy("README.md")).toEqual([]);
  });
});
