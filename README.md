# MeFlow

> **Multi-Tenant Mezon Bot & Workflow Automation SaaS for SMEs** — built around **Mezon**, seamlessly connecting internal systems (ERP, CRM, Git, Email, Ticketing) via **Elsa Workflows**, **SignalR Edge Nodes**, and an extensible **Plugin SDK**.

---

## Architecture Overview

MeFlow separates a **24/7 Multi-Tenant Cloud Control Plane** (`.NET 10`, `Mezon.Net.Sdk`, `Elsa Workflows 3.10+`, `EF Core 10`, `SignalR`, `Blazor WASM`) from outbound-only **Edge Connectors (`meflow-node`)** running inside SME networks without open inbound firewall ports:

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/diagrams/system-topology-dark.svg" />
    <img src="docs/diagrams/system-topology-light.svg" alt="MeFlow Hybrid Cloud System Topology" width="100%" />
  </picture>
</p>

> Explore the interactive viewer: [docs/diagrams/system-topology.html](docs/diagrams/system-topology.html) · Full details & Database ERD: [System Architecture Blueprint](docs/architecture.md)

---

## Technology Stack

- **Backend & Worker**: `.NET 10`, ASP.NET Core Web API (`MeFlow.slnx`)
- **Mezon Integration**: [`Mezon.NET`](https://github.com/huy-buidoanquang/Mezon.NET) (`Mezon.Net.Sdk` Bot SDK & Dual/Socket Gateway)
- **Workflow Engine**: `Elsa Workflows 3.10+` (`Elsa.Tenants` for multi-tenancy + `Elsa Studio`)
- **Persistence**: `EF Core 10` supporting **SQLite (WAL)** (self-host/dev), **PostgreSQL (`Npgsql`)**, and **Azure SQL (`SqlServer`)** (Cloud SaaS)
- **Edge / Hybrid Execution**: Outbound `SignalR` (`wss://<hub>/hubs/nodes`) ↔ On-Premises / Desktop `meflow-node` agent
- **Frontend**: `Blazor WebAssembly` (Graphite Design System) + Embedded `Elsa Studio` (`/studio`)
- **Scale & Observability**: `Redis` (SignalR Backplane, Distributed Locks, L2 Cache) & `OpenTelemetry` (OTLP traces/logs)

---

## MeFlow SaaS vs. Mezon Assistant

| | **MeFlow** *(this repository)* | **Mezon Assistant** |
| --- | --- | --- |
| **Target Audience** | SMEs / Multi-department Teams (Multi-tenant SaaS) | Individuals / Solo Developers |
| **Stack** | `.NET 10` + `Mezon.NET` + `Elsa Workflows` + `Blazor WASM` | Go Daemon + Embedded ES Modules + `skills/` for Coding Agents |
| **Deployment** | Cloud SaaS + Hybrid `meflow-node` connecting internal networks | Single binary running locally / homelab |

---

## Development Workflow (Issue-First & OpenSpec)

MeFlow follows an **Issue-First + Spec-Driven Development** lifecycle powered by [OpenSpec](https://github.com/Fission-AI/OpenSpec):

1. **Issue First**: Every change starts from a GitHub Issue using the structured forms in [`.github/ISSUE_TEMPLATE/`](.github/ISSUE_TEMPLATE) (`OpenSpec Change Proposal`, `Feature request`, `Bug report`, or `Docs`).
2. **2-PR Feature Flow**:
   - **Proposal PR (`Part of #<issue>`)**: Touches only `openspec/changes/<change-id>/` (`proposal.md`, delta `specs/`, `design.md`, `tasks.md`), reusing canonical capabilities from [openspec/specs/README.md](openspec/specs/README.md).
   - **Implementation PR (`Closes #<issue>`)**: Implements code + unit/Testcontainers tests, checks off `- [x]` in `tasks.md`, and passes security review.
3. **Archive**: Run `openspec archive <change-id>` after merge to sync delta specs into `openspec/specs/` and update issue lifecycle labels (`openspec:archived`).
4. **Bugs & Docs**: Use a single PR (`Closes #<issue>`), modifying `openspec/` only when a spec-level behavior contract changes.

### Baseline Verification Commands

```bash
dotnet build
dotnet test
npx --yes @fission-ai/openspec@latest validate --all
```

See [CONTRIBUTING.md](CONTRIBUTING.md) and [openspec/config.yaml](openspec/config.yaml) for full contribution rules and spec authoring guidelines.

---

## AI Coding Agents & Skills

MeFlow keeps a **single canonical source of truth** tracked in Git (`AGENTS.md`, `.agents/skills/meflow-*`, `.agents/agents/meflow-*.md`) with zero duplicated tool directories. Tool-specific adapters (for **Antigravity**, **Claude Code**, **Oh My Pi / OMP**, and **OpenCode**) and external skills (`openspec-*`, `archify`) are initialized locally and gitignored:

```bash
# Bootstrap local harness adapters for your tool (antigravity | claude | omp | opencode | all)
./scripts/init-agent.sh claude

# Or bootstrap + install OpenSpec and Archify skills in one command
./scripts/init-agent.sh all --with-external
```

See [AI Agent Setup Guide](docs/agent-setup.md) and [scripts/init-agent.sh](scripts/init-agent.sh) for full manual and automated setup instructions.

- **Engineering Rules**: [AGENTS.md](AGENTS.md)
- **Canonical MeFlow Skills** ([`.agents/skills/`](.agents/skills)):
  - `meflow-issue-spec-sync` — GitHub Issues, PRs, milestones, and OpenSpec lifecycle sync
  - `meflow-dotnet-architecture` — `.NET 10` solution DAG, EF Core 10 multi-provider, `ITenantScoped`, Vault, Outbox, OTel
  - `meflow-mezon-hitl` — `MezonBotPoolManager`, 3.2 KB UTF-16 card chunking, 3-layer `ClientSupplied` guard, DM sync
  - `meflow-elsa-workflow` — `Elsa.Tenants`, persistent Bookmarks, Jint/Liquid sandbox (C# Evaluator disabled)
  - `meflow-edge-plugin` — `MeFlow.Abstractions`, outbound `meflow-node`, `NodeRouter`, `OfflinePolicy`, `src/Plugins/*`
  - `meflow-blazor-studio` — Blazor WASM Graphite UI, Elsa Studio `/studio`, `/hubs/portal` Approval Inbox, dynamic schema forms
  - `meflow-verify-security` — Pre-PR / pre-archive build, Testcontainers verification, and NFR-1..NFR-6 security audit
- **Canonical Agents** ([`.agents/agents/`](.agents/agents)):
  - `meflow-architect-spec` — OpenSpec authoring & GitHub Issue/PR coordination (no `src/` edits)
  - `meflow-backend-engineer` — `Abstractions`, `Protocol`, `Core`, `Persistence`, `Workflows.Elsa`, `Hub`
  - `meflow-mezon-edge-engineer` — `MeFlow.Mezon`, `MeFlow.Node`, `src/Plugins/*`
  - `meflow-frontend-engineer` — `MeFlow.Web.Client` (Blazor WASM, Graphite UI, Elsa Studio)
  - `meflow-security-qa-reviewer` — Read-only verification, Testcontainers, NFR & OpenSpec compliance gate
- **Self-Installed External Skills**: `openspec-*` ([OpenSpec](https://github.com/Fission-AI/OpenSpec)) and `archify` / `archify-pr` ([Archify](https://github.com/tt-a1i/archify)).

---

## Roadmap & Tracking

Active roadmap tracking lives on [GitHub Issues & Milestones](https://github.com/dnd288/meflow/issues):

- **Phase 1 — Dogfood MVP (`Tenant #1`)** *(Milestone: `Phase 1: Dogfood MVP`)*:
  - Tracked by Umbrella Epic [`#7`](https://github.com/dnd288/meflow/issues/7) covering 6 ordered OpenSpec changes ([`#1`](https://github.com/dnd288/meflow/issues/1)–[`#6`](https://github.com/dnd288/meflow/issues/6)): Foundation `.NET 10` + Tenant Isolation, Mezon Bot Pool & 3-Layer Security, Elsa 3.10+ Sandbox & ApprovalHub, Outbound `meflow-node` & Plugin SDK, Blazor Portal + Elsa Studio, and 3 Dogfood Flows (PR Review, Email Triage, Webhook Approval).
- **Phase 2 — Closed Beta (5–10 SMEs)** *(Milestone: `Phase 2: Closed Beta`)*: Official Shared Bot + Mezon OAuth2 onboarding, SME Template Store, Encrypted Secrets Vault, RBAC, and self-host Docker packaging.
- **Phase 3 — Public Launch & Plugin Marketplace** *(Milestone: `Phase 3: Public Launch & Marketplace`)*: Billing & quota metering, Redis multi-replica backplane, and third-party Connectors (MISA, KiotViet, Lark, Zalo OA, Odoo).

---

## Documentation Index

- **[Product Requirements Document (PRD)](docs/prd.md)** — Problem statement, SME personas, functional requirements (`FR-1`..`FR-5`), NFRs (`NFR-1`..`NFR-6`), and delivery KPIs.
- **[System Architecture Blueprint](docs/architecture.md)** — Topology, `.NET 10` solution layout (`MeFlow.slnx`), multi-tenancy & security design, Cloud↔Edge protocol, database schema, and scaling stages.
- **[AI Agent Setup Guide](docs/agent-setup.md)** — Bootstrap instructions for Antigravity, Claude Code, OMP, OpenCode, OpenSpec, and Archify.
- **[Capability Map](openspec/specs/README.md)** — Canonical OpenSpec capability paths under `openspec/specs/`.
- **[Engineering Rules](AGENTS.md)** — Non-negotiable architectural and security invariants.
- **[Contributing Guide](CONTRIBUTING.md)** — Issue-First workflow, 2-PR rules, and PR checklist.
