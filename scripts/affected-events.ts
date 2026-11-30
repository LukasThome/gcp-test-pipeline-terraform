/**
 * Turns the Nx "affected" result of a staging deploy into events for the
 * shared Pub/Sub topic. One event per affected application, plus a
 * CONTRACT_CHANGED event for every affected application that consumes an
 * affected contract library. Libraries never produce events on their own:
 * the applications that depend on them are already in the affected set.
 *
 * Usage (inside the deploy pipeline):
 *   nx show projects --affected --base=$LAST_STAGING_SHA --head=$SHA --json > affected.json
 *   nx graph --file=graph.json
 *   tsx scripts/affected-events.ts --affected affected.json --graph graph.json --sha $SHA
 * Prints one JSON event per line (NDJSON), ready for `gcloud pubsub topics publish`.
 */
import { readFileSync } from "node:fs";
import { pathToFileURL } from "node:url";

export type EventType = "DEPLOY_COMPLETED" | "NIGHTLY_REGRESSION" | "CONTRACT_CHANGED";

export interface StagingEvent {
  event_type: EventType;
  team: string;
  project: string;
  sha: string;
  env: "staging";
  published_at: string;
}

export interface GraphNode {
  name: string;
  type: "app" | "lib" | "e2e";
  data: { tags?: string[] };
}

export interface ProjectGraph {
  nodes: Record<string, GraphNode>;
  dependencies: Record<string, { source: string; target: string }[]>;
}

export class UnownedApplicationError extends Error {}

const TEAM_TAG = "team:";
const CONTRACT_TAG = "type:contract";

export function teamOf(node: GraphNode): string | undefined {
  const tags = (node.data.tags ?? []).filter((t) => t.startsWith(TEAM_TAG));
  if (tags.length > 1) {
    throw new UnownedApplicationError(`${node.name} has more than one team tag: ${tags.join(", ")}`);
  }
  return tags[0]?.slice(TEAM_TAG.length);
}

const isContract = (node: GraphNode) => (node.data.tags ?? []).includes(CONTRACT_TAG);

export function buildEvents(input: {
  affected: string[];
  graph: ProjectGraph;
  sha: string;
  now?: Date;
}): StagingEvent[] {
  const { affected, graph, sha } = input;
  const publishedAt = (input.now ?? new Date()).toISOString();
  const affectedSet = new Set(affected);

  for (const name of affected) {
    if (!graph.nodes[name]) throw new Error(`Affected project "${name}" is not in the project graph`);
  }

  const affectedContracts = new Set(affected.filter((name) => isContract(graph.nodes[name])));
  const apps = affected.filter((name) => graph.nodes[name].type === "app").sort();

  const events: StagingEvent[] = [];
  const base = { sha, env: "staging" as const, published_at: publishedAt };

  for (const app of apps) {
    const team = teamOf(graph.nodes[app]);
    // An application nobody owns would silently never be tested: fail the deploy instead.
    if (!team) throw new UnownedApplicationError(`Application "${app}" has no team:<name> tag`);

    events.push({ event_type: "DEPLOY_COMPLETED", team, project: app, ...base });

    const consumesChangedContract = (graph.dependencies[app] ?? []).some(
      (dep) => affectedContracts.has(dep.target) && affectedSet.has(dep.target),
    );
    if (consumesChangedContract) {
      events.push({ event_type: "CONTRACT_CHANGED", team, project: app, ...base });
    }
  }

  return events;
}

function argValue(args: string[], flag: string): string {
  const i = args.indexOf(flag);
  if (i === -1 || !args[i + 1]) throw new Error(`Missing ${flag}`);
  return args[i + 1];
}

export function main(args: string[]): string {
  const affected = JSON.parse(readFileSync(argValue(args, "--affected"), "utf8")) as string[];
  const graph = (JSON.parse(readFileSync(argValue(args, "--graph"), "utf8")) as { graph: ProjectGraph }).graph;
  const sha = argValue(args, "--sha");
  return buildEvents({ affected, graph, sha })
    .map((e) => JSON.stringify(e))
    .join("\n");
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const out = main(process.argv.slice(2));
  if (out) process.stdout.write(out + "\n");
}
