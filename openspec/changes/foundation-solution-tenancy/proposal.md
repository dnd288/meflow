# Proposal: Foundation .NET 10 Solution, Multi-Provider EF Core 10 & Tenant Isolation

- **GitHub Issue:** #1 (Child of Epic #7)
- **Change ID:** `foundation-solution-tenancy`
- **Delivery Phase:** Phase 1 — Dogfood MVP
- **PRD / Architecture References:** `FR-5.1`, `FR-5.2`, `NFR-1`, `NFR-4`, `NFR-5`; `docs/architecture.md` Sections 2, 3.1, 5

## Why

MeFlow currently has product requirements, architecture blueprints, and database diagrams, but no compiled `.NET 10` solution or persistence foundation. Establishing the modular solution boundaries, fail-closed multi-tenant data isolation, per-tenant encrypted credentials vault, transactional outbox/idempotency primitives, and OpenTelemetry baseline first prevents cross-tenant leakage and architectural coupling before building Mezon (`#2`), Elsa (`#3`), Edge Node (`#4`), Portal (`#5`), and Plugin (`#6`) runtimes.

## What Changes

- **Solution Blueprint & Dependency Boundaries**: Scaffold `MeFlow.slnx` with shared build/package defaults and acyclic module boundaries spanning `MeFlow.Abstractions`, `MeFlow.Protocol`, `MeFlow.Mezon`, `MeFlow.Core`, `MeFlow.Persistence`, `MeFlow.Workflows.Elsa`, `MeFlow.Hub`, `MeFlow.Node`, `MeFlow.Web.Client`, `MeFlow.UnitTests`, and `MeFlow.IntegrationTests`, plus automated architectural verification guaranteeing `src/Plugins/*` modules reference only `MeFlow.Abstractions`.
- **Fail-Closed Tenant Isolation**: Introduce scoped tenant context resolution, automatic tenant scoping on all business entities, automatic tenant stamping and cross-tenant write/delete rejection, and an explicitly bounded pre-authentication bootstrap lookup surface for tenant slugs, node token hashes, and shared-bot clan bindings.
- **Multi-Provider EF Core 10 Persistence**: Support PostgreSQL (SaaS default), Azure SQL, and SQLite (WAL mode) through unified domain entities, provider-isolated column configurations, initial schema migrations, and consistent integer optimistic concurrency tokens (`row_version`) across stateful records (`APPROVALS`, `JOBS`, `OUTBOX_MESSAGES`).
- **Transactional Outbox & Idempotency**: Add tenant-scoped transactional outbox persistence/dispatch (atomic with domain writes, retry/dead-letter handling, tenant and trace restoration) and tenant-scoped idempotency deduplication with configurable TTL expiration.
- **Per-Tenant Encrypted Secrets Vault**: Store and retrieve encrypted tenant credentials via per-tenant cryptographic isolation, expose metadata-only API contracts (`/api/credentials`) gated by fail-closed authentication and workspace role authorization, and redact secrets from all responses, errors, and logs.
- **OpenTelemetry Observability Baseline**: Emit structured logs and distributed traces with canonical correlation attributes (`tenant_id`, `workflow_instance_id`, `correlation_id`, `node_id`), propagate trace/tenant context across outbox async boundaries, support optional OTLP export, and exclude sensitive headers/secrets from telemetry.
- **Non-Goals**:
  - Billing plans and quota enforcement UI (`tenancy/quotas-billing`, deferred to Phase 2/3)
  - Multi-replica Redis SignalR backplane and Redis distributed locks (Phase 2/3)
  - Mezon Bot Pool, 3.2 KB card chunker, and 3-layer interaction security handler (`#2`)
  - Elsa Workflows runtime, Jint/Liquid sandbox, and ApprovalHub (`#3`)
  - Outbound SignalR `meflow-node` execution runtime and Plugin SDK loaders (`#4`)
  - Blazor WASM Portal UI and embedded Elsa Studio (`#5`)
  - Phase 1 core plugins and dogfood workflow templates (`#6`)

## Capabilities

### New Capabilities

- `tenancy/tenant-isolation`: Multi-provider persistence parity, fail-closed tenant read/write isolation, strictly bounded bootstrap lookups, optimistic concurrency control, tenant-scoped outbox/idempotency primitives, and acyclic plugin/solution module boundaries.
- `tenancy/secrets-vault`: Per-tenant encrypted credential storage and rotation, metadata-only APIs, fail-closed auth/RBAC enforcement, and secret redaction across logs and error payloads.
- `observability/telemetry`: Canonical correlation tagging (`tenant_id`, `workflow_instance_id`, `correlation_id`, `node_id`), asynchronous outbox context propagation, configurable OTLP export, and telemetry secret exclusion.

### Modified Capabilities

None (initial living specification baseline).

## Security & Invariant Impact

- **Tenant Isolation (`NFR-1`)**: Directly establishes the fail-closed tenant resolution contract, automatic read filtering, write/delete mutation guards, tenant-scoped unique constraints for credentials and idempotency keys, and strictly isolated pre-authentication bootstrap lookup surface.
- **Workflow Sandboxing (`NFR-2`)**: No workflow expression evaluator or runtime execution engine is introduced in this change. Module dependency checks enforce boundary isolation between `src/Plugins/*`, `MeFlow.Abstractions`, and cloud host/workflow modules. C# Evaluator disablement and Liquid/Jint sandboxing land in `#3`.
- **Mezon Interaction Security (`NFR-3`)**: Persists the `APPROVALS` and `JOBS` schemas with integer `row_version` concurrency tokens required by future atomic `PENDING -> PROCESSING` guards. No Mezon client, interactive card builder, or `ClientSupplied` button handler runtime is introduced in this change (lands in `#2` and `#3`).
- **Hub ↔ Node Protocol**: Scaffolds `MeFlow.Protocol` and persists the `NODES` (`token_hash`) and `JOBS` schemas. No SignalR hub, node pairing flow, or remote job execution runtime is introduced in this change (lands in `#4`).

## Impact

- **Tracking**: GitHub Issue `#1` (child of Epic `#7`, Phase 1: Dogfood MVP).
- **Downstream Unblocked Changes**: `#2` (`mezon-bot-pool-hitl-cards`), `#3` (`elsa-sandbox-hitl-bookmarks`), `#4` (`edge-node-signalr-protocol`), `#5` (`portal-blazor-elsa-studio`), and `#6` (`mvp-core-plugins-flows`).
- **Affected Systems & Surfaces**:
  - Solution build graph (`MeFlow.slnx`, `Directory.Build.props`, `Directory.Packages.props`, initial `src/*` and `tests/*` projects).
  - Database schema across PostgreSQL, Azure SQL, and SQLite (WAL), including initial migrations and future ERD diagram synchronization in the Implementation PR.
  - ASP.NET Core Data Protection key-ring configuration and authenticated `/api/credentials` metadata HTTP surface.
  - OpenTelemetry tracing/logging middleware, outbox background worker context propagation, and OTLP exporter configuration.
