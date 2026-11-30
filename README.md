# gcp-test-pipeline-terraform

[![CI](https://github.com/LukasThome/gcp-test-pipeline-terraform/actions/workflows/ci.yml/badge.svg)](https://github.com/LukasThome/gcp-test-pipeline-terraform/actions/workflows/ci.yml)

Event-driven test pipelines on GCP, defined with Terraform. A staging deploy publishes **only the affected projects** (computed by Nx) to a shared Pub/Sub topic. Each team owns its own Cloud Build triggers, in its own folder, and runs tests only for the events it cares about.

The setup is simulated: two GCP projects (`acme-shared-staging` and `acme-teams-ci`) and three teams (`checkout`, `catalog`, `payments`). Everything here is validated in CI **without a GCP account**: Terraform runs against a mocked Google provider, and the Nx and event logic run for real.

> Author: **Lucas Thome**, QA Engineer. This repo shows how I design test infrastructure: who runs what, when, and how we know it keeps working.

---

## The problem it solves

In a monorepo with many teams, running every team's suite on every staging deploy is slow and noisy. Hand-maintained "who depends on what" lists go stale. Here:

1. Nx already knows the dependency graph, so it decides **who is affected**.
2. The deploy publishes one event per affected app to a **shared topic** owned by the platform team.
3. Each team declares **which event types it consumes** in its own folder. Its trigger filters the topic and ignores everything else.

```mermaid
flowchart LR
  subgraph repo[Monorepo]
    NX[Nx workspace<br/>apps + libs tagged team:*]
  end
  subgraph shared[GCP project: acme-shared-staging]
    DEPLOY[Cloud Build<br/>deploy-staging.yaml]
    TOPIC[(Pub/Sub topic<br/>staging-events<br/>Avro schema)]
    SCHED[Cloud Scheduler<br/>nightly]
    AUDIT[audit subscription] --> DLQ[(DLQ)]
  end
  subgraph teams[GCP project: acme-teams-ci]
    T1[team-checkout trigger]
    T2[team-catalog trigger]
    T3[team-payments trigger]
  end
  NX -- nx affected --> DEPLOY
  DEPLOY -- 1 event per affected app --> TOPIC
  SCHED -- NIGHTLY_REGRESSION, team=all --> TOPIC
  TOPIC --> AUDIT
  TOPIC -- filter: own team + chosen events --> T1 & T2 & T3
```

## Event contract

Every message is validated by Pub/Sub against [`contracts/staging-event.avsc`](contracts/staging-event.avsc) at publish time. Triggers route on fields of the validated body, so a half-formed event never reaches a team.

| Event | Published when | `team` |
|---|---|---|
| `DEPLOY_COMPLETED` | an app is affected by a staging deploy | owner of the app |
| `CONTRACT_CHANGED` | an affected app depends on an affected `type:contract` lib | owner of the app |
| `NIGHTLY_REGRESSION` | Cloud Scheduler, weekdays 03:00 UTC | `all` (broadcast) |

Who consumes what (each team chose it in `envs/teams-ci/team-*/main.tf`):

| Team | DEPLOY_COMPLETED | CONTRACT_CHANGED | NIGHTLY_REGRESSION |
|---|:-:|:-:|:-:|
| checkout | ✅ | ✅ | |
| catalog | ✅ | | ✅ |
| payments | ✅ | ✅ | ✅ |

## What a change triggers

These are asserted by [`tests/nx-affected.test.ts`](tests/nx-affected.test.ts), which runs the real Nx CLI on [`workspace/`](workspace):

| Changed file | Events published |
|---|---|
| `workspace/apps/catalog/...` | `DEPLOY_COMPLETED:catalog` |
| `workspace/libs/shared-ui/...` | `DEPLOY_COMPLETED:catalog`, `DEPLOY_COMPLETED:checkout` (payments doesn't use it) |
| `workspace/libs/payments-contract/...` | deploy **and** contract events for checkout (consumer) and payments (provider) |
| anything outside the workspace | nothing |

## Repository layout

```
contracts/            Avro schema shared by Terraform, the publisher and the tests
modules/
  event-bus/          topic + schema + audit subscription + DLQ + IAM
  team-trigger/       Pub/Sub-triggered Cloud Build trigger with a CEL filter, per-team runner SA
  nightly/            Cloud Scheduler → NIGHTLY_REGRESSION broadcast
envs/
  shared-staging/     root for the shared project (platform team owns it)
  teams-ci/team-*/    one Terraform root per team: own folder, own state
workspace/            Nx monorepo: 3 apps (team:*), shared-ui lib, payments-contract lib
scripts/
  affected-events.ts  nx affected + project graph → NDJSON events
pipelines/
  deploy-staging.yaml publishes affected events (runs in the shared project)
  team-tests.yaml     what every team trigger runs
```

## How it is tested

| Layer | Tool | Examples of what it guarantees |
|---|---|---|
| Terraform logic | `terraform test` with `mock_provider` (24 runs) | each trigger's CEL filter matches its own team only; a team that skipped the nightly never matches the broadcast; runner SA is logs-only |
| Guardrails | variable validations + preconditions, tested with `expect_failures` | unknown event types, the reserved team name `all`, short topic ids, humans as publishers, a principal that both publishes and consumes: all rejected at plan time |
| Event publisher | Vitest unit tests | libs never publish; contract changes reach provider and consumer; an app without a `team:` tag **fails the deploy** instead of silently never being tested |
| Contract | Avro validation with `avsc` | every event the publisher can produce, and the nightly payload Terraform schedules, is accepted by the topic schema |
| Cross-file drift | Vitest | every `${_VAR}` in `team-tests.yaml` is provided by the trigger and vice versa; the build handles every event type in the schema |
| Nx integration | real `nx show projects --affected --files=...` | the table above |
| Static checks | `terraform fmt`, `validate`, TFLint, Trivy (IaC misconfig) | style, provider constraints, insecure configuration |

```bash
npm ci && npm test                    # events, contract, pipelines, Nx affected
cd modules/team-trigger && terraform init -backend=false && terraform test
```

## What this does not prove

The mocked provider checks **my logic**, not Google's behaviour. Things that only a real apply would confirm:

- a Cloud Build trigger in `acme-teams-ci` creating its subscription on a topic in `acme-shared-staging` with exactly the IAM granted here;
- the CEL filter and `$(body.message.data.*)` substitutions behaving as documented on real messages;
- the GitHub connection that `source_to_build` / `git_file_source` need.

Next step: apply both roots in a sandbox project and record the evidence (trigger runs per changed file).

## Design decisions

- **Routing on the message body, not attributes:** the schema validates the body, so routing fields are guaranteed to exist and be well-formed.
- **One Terraform root per team:** teams change their triggers without touching anyone else's state or waiting for platform review.
- **Producers and consumers are disjoint:** enforced by a precondition, so a team trigger can never publish events that wake other teams.
- **Unowned apps fail loudly:** an app without a `team:` tag would never be tested, so the deploy stops instead.
- **DLQ on the audit subscription only:** Cloud Build owns the subscriptions behind triggers, so the audit subscription is where undeliverable traffic becomes visible.
