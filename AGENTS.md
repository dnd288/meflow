# MeFlow Engineering Rules

> **MeFlow** is a Multi-Tenant Mezon Bot & Workflow Automation SaaS for SMEs (`.NET 10`, `Mezon.Net.Sdk`, `Elsa Workflows 3.10+`, `EF Core 10`, `SignalR`, `Blazor WASM`, `OpenTelemetry`).
> Authoritative references: [docs/prd.md](docs/prd.md), [docs/architecture.md](docs/architecture.md), [openspec/specs/README.md](openspec/specs/README.md).

---

## 1. Issue-First & OpenSpec 2-PR Discipline

Every feature or behavioral change follows **Issue-First + OpenSpec**:
1. Start from an approved GitHub Issue (`.github/ISSUE_TEMPLATE/openspec_change.yml` or `feature_request.yml`).
2. **Proposal PR (`Part of #<issue>`)**: Create/update only `openspec/changes/<change-id>/` (`proposal.md`, delta `specs/`, `design.md`, `tasks.md`). Reuse canonical capability paths from `openspec/specs/README.md`.
3. **Implementation PR (`Closes #<issue>`)**: Implement code + tests, check off `[x]` in `tasks.md`, pass `dotnet test`, `openspec validate --all`, and security review.
4. **Archive**: Run `openspec archive <change-id>` after merge to sync delta specs into `openspec/specs/` and update issue labels (`openspec:archived`).
5. **Bugs / Docs**: Use a single PR (`Closes #<issue>`), touching `openspec/` only if a spec-level behavior contract changes.

---

## 2. Non-Negotiable Architectural & Security Invariants

1. **Strict Tenant Isolation (`NFR-1`)**:
   - Every business entity must implement `ITenantScoped { Guid TenantId { get; } }`.
   - `MeFlowDbContext` enforces EF Core Global Query Filters (`e => e.TenantId == _tenantContext.TenantId`) and auto-stamps `TenantId` in `SaveChangesAsync`.
   - `Elsa.Tenants` uses a custom `ITenantResolver` backed by `ITenantContext`. Never query or cache across tenants without explicit system-level isolation tests.
2. **Zero-Trust Workflow Sandboxing (`NFR-2`)**:
   - **C# Evaluator is strictly disabled** on Cloud Hub for tenant workflows.
   - Allow only **Liquid templates**, bounded **Jint JavaScript** (128 MB RAM / 2 s CPU / max statements), and vetted typed Activities.
   - Shell, local Git, coding-agent CLI, and internal database queries execute exclusively on that tenant's own `meflow-node`, never on Cloud Hub.
3. **3-Layer Mezon Interaction Guard (`NFR-3`)**:
   - `Mezon.Net.Sdk` `MessageButtonClicked` may carry `ActorTrust = ClientSupplied`. Never trust caller identity blindly.
   - Require all 3 layers before resuming any Elsa Bookmark:
     1. Valid `apv:<ulid>:<hmac-sha256>` CustomId signature.
     2. DB `ApprovalRecord` match on `TenantId`, `AllowedActorUserIds`, and `Status == Pending`.
     3. Atomic optimistic concurrency transition (`PENDING -> PROCESSING`, `row_version + 1`).
4. **Mezon Transport Limits**:
   - Interactive DM cards must pass through `InteractiveCardBuilder` with **3.2 KB UTF-16 safe chunking** (never split surrogate pairs or break Markdown).
5. **Project Dependency DAG (`MeFlow.slnx`)**:
   - `src/Plugins/*` **may reference ONLY `MeFlow.Abstractions`** (never `Core`, `Persistence`, `Mezon`, `Workflows.Elsa`, or `Hub`).
   - Keep `MeFlow.Workflows.Elsa` as thin Activity/Trigger adapters delegating business state & locking to `MeFlow.Core`.
6. **Multi-Provider EF Core 10**:
   - Support **PostgreSQL (`Npgsql`)**, **Azure SQL (`SqlServer`)**, and **SQLite (WAL)**. Avoid single-provider SQL hacks outside provider-specific configurations.
7. **Reliability, Idempotency & Secrets (`NFR-4`, `FR-5.2`)**:
   - Use Transactional Outbox + Idempotency Keys for external side effects and job dispatch.
   - Encrypt credentials per-tenant via ASP.NET Core Data Protection / KMS; never log or return plaintext secrets from APIs.
8. **Cross-Platform Edge Node & Telemetry (`NFR-5`, `NFR-6`)**:
   - `meflow-node` is outbound-only (`wss://<hub>/hubs/nodes`) and cross-platform (Linux/macOS/Windows); never assume `/` path separators or open inbound firewall ports.
   - Propagate OpenTelemetry tags (`tenant_id`, `workflow_instance_id`, `correlation_id`, `node_id`).
9. **Diagrams & Visuals (Archify-Only, No Mermaid)**:
   - Never write raw Mermaid code blocks in `README.md`, `docs/`, or `openspec/` documents.
   - Use the **`archify`** skill (and **`archify-pr`** for PR diffs) to generate typed JSON IR, interactive HTML, and Camo-safe dual-theme SVGs (`-light.svg` / `-dark.svg` via `<picture>`) under `docs/diagrams/`.

---

## 3. Specialized Skills & Agents

Canonical MeFlow skills and agent playbooks live solely in **`.agents/skills/meflow-*`** and **`.agents/agents/meflow-*.md`**. External skills (`openspec-*`, `archify`, `archify-pr`) and tool-specific harness adapters (`.claude/`, `.omp/`, `.opencode/`, `CLAUDE.md`) are developer-local and gitignored — run `./scripts/init-agent.sh <tool>` per [docs/agent-setup.md](docs/agent-setup.md).

### Skills (`.agents/skills/meflow-*` + developer-installed `openspec-*` / `archify`)
| Skill | Use When |
|---|---|
| `openspec-*` | Exploring, proposing, applying, updating, syncing, or archiving OpenSpec changes (self-installed) |
| `archify` / `archify-pr` | Creating/updating validated architecture, workflow, sequence, or ERD diagrams & PR walkthroughs (self-installed) |
| `meflow-issue-spec-sync` | Creating/updating GitHub Issues, PRs, labels, and syncing `openspec/changes/*` status |
| `meflow-dotnet-architecture` | Scaffolding or modifying `MeFlow.slnx`, `Core`, `Persistence`, `Hub`, Vault, Outbox, OTel |
| `meflow-mezon-hitl` | Working on `MeFlow.Mezon`, Bot Pool, 3.2 KB Card Chunker, 3-layer HMAC/Lock guard, DM sync |
| `meflow-elsa-workflow` | Working on `MeFlow.Workflows.Elsa`, `Elsa.Tenants`, Bookmarks, Jint/Liquid sandbox, Templates |
| `meflow-edge-plugin` | Working on `MeFlow.Node`, `MeFlow.Abstractions`, `MeFlow.Protocol`, `src/Plugins/*`, `OfflinePolicy` |
| `meflow-blazor-studio` | Working on `MeFlow.Web.Client`, Graphite UI, Elsa Studio `/studio`, Approval Inbox, schema forms |
| `meflow-verify-security` | Running pre-PR / pre-archive build, Testcontainers tests, `openspec validate`, and NFR audit |

### Canonical Agents (`.agents/agents/meflow-*.md`)
- **`meflow-architect-spec`**: Specs, `openspec/changes/*`, and GitHub Issues/PR coordination (no `src/` edits).
- **`meflow-backend-engineer`**: `Abstractions`, `Protocol`, `Core`, `Persistence`, `Workflows.Elsa`, `Hub`, and tests.
- **`meflow-mezon-edge-engineer`**: `MeFlow.Mezon`, `MeFlow.Node`, `src/Plugins/*`, and tests.
- **`meflow-frontend-engineer`**: `MeFlow.Web.Client` (Blazor WASM, Graphite UI, Elsa Studio, SignalR Inbox).
- **`meflow-security-qa-reviewer`**: Read-only security, tenant isolation, Testcontainers, and OpenSpec verification gate.

*(In Antigravity, spawn matching subagents via `define_subagent`/`invoke_subagent` using `.agents/agents/<name>.md` as the system prompt playbook. For Claude Code, OMP, or OpenCode, generate local adapters with `./scripts/init-agent.sh`.)*

---

## 4. Verification Baseline

Before marking implementation tasks done or requesting review:
```bash
dotnet build
dotnet test
npx --yes @fission-ai/openspec@latest validate --all
```
