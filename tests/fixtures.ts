import type { ProjectGraph } from "../scripts/affected-events";

// Mirrors workspace/: three team apps, a shared UI lib and a contract lib.
export const graph: ProjectGraph = {
  nodes: {
    checkout: { name: "checkout", type: "app", data: { tags: ["team:checkout"] } },
    catalog: { name: "catalog", type: "app", data: { tags: ["team:catalog"] } },
    payments: { name: "payments", type: "app", data: { tags: ["team:payments"] } },
    "shared-ui": { name: "shared-ui", type: "lib", data: { tags: ["scope:shared"] } },
    "payments-contract": {
      name: "payments-contract",
      type: "lib",
      data: { tags: ["scope:shared", "type:contract"] },
    },
  },
  dependencies: {
    checkout: [
      { source: "checkout", target: "shared-ui" },
      { source: "checkout", target: "payments-contract" },
    ],
    catalog: [{ source: "catalog", target: "shared-ui" }],
    payments: [{ source: "payments", target: "payments-contract" }],
    "shared-ui": [],
    "payments-contract": [],
  },
};

export const now = new Date("2026-11-30T12:00:00.000Z");
export const sha = "abc1234";
