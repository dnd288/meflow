# GitHub Labels & OpenSpec Lifecycle Reference

## Lifecycle Labels (Mutually Exclusive Progression)

| Label | Color | Meaning |
|---|---|---|
| `needs-triage` | `#ededed` | Newly filed issue awaiting maintainer triage |
| `approved` | `#0e8a16` | Problem & scope approved; ready for OpenSpec proposal |
| `openspec:proposal` | `#1d76db` | `openspec/changes/<id>/` proposal PR is open or under review (`Part of #N`) |
| `openspec:in-progress` | `#fbca04` | Proposal accepted; implementation tasks in `tasks.md` are underway |
| `openspec:verified` | `#5319e7` | Implementation PR verified (`dotnet test`, `openspec validate`, NFR audit) |
| `openspec:archived` | `#2ea44f` | Change archived into `openspec/specs/` and `openspec/changes/archive/` |

## Phase Labels & Milestones

| Label | Milestone | Scope |
|---|---|---|
| `phase:1-mvp` | `Phase 1: Dogfood MVP` | Core `.NET 10` solution (`Tenant #1`) + PR Review, Email Triage, Webhook Approval |
| `phase:2-beta` | `Phase 2: Closed Beta` | Official Shared Bot, Mezon OAuth2, Template Store, Vault, RBAC, Docker self-host |
| `phase:3-ga` | `Phase 3: Public Launch & Marketplace` | Billing/Quotas, Redis multi-replica backplane, 3rd-party Plugin Marketplace |

## Area Labels

`area:core`, `area:mezon`, `area:elsa`, `area:edge-node`, `area:plugins`, `area:portal`, `area:security`, `area:infra`

## Type Labels

- `spec` — OpenSpec-tracked capability change
- `epic` — Phase or multi-change umbrella tracker
- `bug`, `enhancement`, `documentation` — Standard GitHub issue types
