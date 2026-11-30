import { describe, expect, it } from "vitest";
import { buildEvents, UnownedApplicationError, type ProjectGraph } from "../scripts/affected-events";
import { graph, now, sha } from "./fixtures";

const run = (affected: string[], g: ProjectGraph = graph) => buildEvents({ affected, graph: g, sha, now });
const summary = (affected: string[]) => run(affected).map((e) => `${e.event_type}:${e.team}`);

describe("buildEvents", () => {
  it("only the changed team runs when a single app is affected", () => {
    expect(summary(["checkout"])).toEqual(["DEPLOY_COMPLETED:checkout"]);
  });

  it("a shared library fans out to every app that depends on it", () => {
    expect(summary(["shared-ui", "checkout", "catalog"])).toEqual([
      "DEPLOY_COMPLETED:catalog",
      "DEPLOY_COMPLETED:checkout",
    ]);
  });

  it("libraries never publish events by themselves", () => {
    expect(run(["shared-ui"])).toEqual([]);
  });

  it("a changed contract notifies provider and consumer with CONTRACT_CHANGED", () => {
    expect(summary(["payments-contract", "checkout", "payments"])).toEqual([
      "DEPLOY_COMPLETED:checkout",
      "CONTRACT_CHANGED:checkout",
      "DEPLOY_COMPLETED:payments",
      "CONTRACT_CHANGED:payments",
    ]);
  });

  it("an app that is affected for another reason does not get CONTRACT_CHANGED", () => {
    expect(summary(["checkout", "payments"])).toEqual(["DEPLOY_COMPLETED:checkout", "DEPLOY_COMPLETED:payments"]);
  });

  it("nothing affected means nothing published", () => {
    expect(run([])).toEqual([]);
  });

  it("stamps every event with the deploy sha, env and time", () => {
    expect(run(["catalog"])[0]).toEqual({
      event_type: "DEPLOY_COMPLETED",
      team: "catalog",
      project: "catalog",
      sha,
      env: "staging",
      published_at: "2026-11-30T12:00:00.000Z",
    });
  });

  it("is deterministic regardless of the order nx returns projects in", () => {
    expect(run(["payments", "catalog", "checkout"])).toEqual(run(["checkout", "payments", "catalog"]));
  });

  it("fails the deploy when an affected app has no owning team", () => {
    const orphan: ProjectGraph = {
      ...graph,
      nodes: { ...graph.nodes, legacy: { name: "legacy", type: "app", data: { tags: [] } } },
      dependencies: { ...graph.dependencies, legacy: [] },
    };
    expect(() => run(["legacy"], orphan)).toThrow(UnownedApplicationError);
  });

  it("fails when an app claims two teams", () => {
    const shared: ProjectGraph = {
      ...graph,
      nodes: {
        ...graph.nodes,
        checkout: { name: "checkout", type: "app", data: { tags: ["team:checkout", "team:payments"] } },
      },
    };
    expect(() => run(["checkout"], shared)).toThrow(/more than one team tag/);
  });

  it("fails on a project that is not in the graph", () => {
    expect(() => run(["ghost"])).toThrow(/not in the project graph/);
  });
});
