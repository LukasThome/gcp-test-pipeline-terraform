import { readFileSync } from "node:fs";
import avro from "avsc";
import { describe, expect, it } from "vitest";
import { buildEvents } from "../scripts/affected-events";
import { graph, now, sha } from "./fixtures";

// The same file Terraform loads into the Pub/Sub schema (envs/shared-staging).
const schema = avro.Type.forSchema(JSON.parse(readFileSync("contracts/staging-event.avsc", "utf8")));
const nightly = JSON.parse(readFileSync("contracts/examples/nightly-event.json", "utf8"));

const valid = (event: unknown) => schema.isValid(event);

describe("staging event contract", () => {
  it("every event the publisher can produce is accepted by the topic schema", () => {
    const events = buildEvents({
      affected: ["payments-contract", "shared-ui", "checkout", "catalog", "payments"],
      graph,
      sha,
      now,
    });
    expect(events.length).toBeGreaterThan(0);
    for (const event of events) expect(valid(event), JSON.stringify(event)).toBe(true);
  });

  it("the nightly broadcast is accepted by the topic schema", () => {
    expect(valid(nightly)).toBe(true);
  });

  it("the nightly example matches what the Terraform scheduler actually publishes", () => {
    const hcl = readFileSync("modules/nightly/main.tf", "utf8");
    const block = hcl.match(/event = \{([\s\S]*?)\n  \}/)?.[1] ?? "";
    const fields = Object.fromEntries([...block.matchAll(/(\w+)\s*=\s*"([^"]*)"/g)].map((m) => [m[1], m[2]]));
    expect(fields).toEqual(nightly);
  });

  it("rejects an event type that is not in the enum", () => {
    expect(valid({ ...nightly, event_type: "DEPLOY_STARTED" })).toBe(false);
  });

  it("rejects an event without a team, so it can never be routed", () => {
    const { team: _team, ...withoutTeam } = nightly;
    expect(valid(withoutTeam)).toBe(false);
  });

  it("rejects environments other than staging", () => {
    expect(valid({ ...nightly, env: "production" })).toBe(false);
  });
});
