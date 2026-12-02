---
name: meflow-dotnet-architecture
description: >-
  Guide .NET 10 solution layout (MeFlow.slnx), strict project dependency DAG,
  EF Core 10 multi-provider persistence, ITenantScoped isolation, CredentialVault,
  Transactional Outbox, IdempotencyService, and OpenTelemetry instrumentation.
  Use when scaffolding projects, adding entities/migrations, or modifying Core,
  Persistence, or Hub.
---

# MeFlow .NET 10 Architecture & Persistence

Authoritative blueprint: [docs/architecture.md](../../../docs/architecture.md).

## 1. Solution Structure & Dependency DAG (`MeFlow.slnx`)

Enforce clean, acyclic dependencies:

```text
MeFlow.Abstractions          (zero internal project refs; plugin contracts only)
MeFlow.Protocol              (shared Hub <-> Node <-> Web.Client SignalR/API DTOs; refs Abstractions if needed)
MeFlow.Mezon                 (Mezon.Net.Sdk, card chunker, HMAC guard; refs Protocol/Abstractions)
MeFlow.Core                  (ApprovalHub, NodeRouter, CredentialVault, Outbox, Idempotency, Quotas)
MeFlow.Persistence           (EF Core 10 DbContext, Global Query Filters, Npgsql/SqlServer/Sqlite)
MeFlow.Workflows.Elsa        (Elsa 3.10+ thin Activities/Triggers, Elsa.Tenants resolver; refs Core)
MeFlow.Hub                   (ASP.NET Core Host, OAuth2, SignalR Hubs, Elsa Studio, WASM host)
MeFlow.Node                  (Cross-platform edge worker daemon; refs Abstractions, Protocol)
MeFlow.Web.Client            (Blazor WASM; refs Protocol)
src/Plugins/*                (ONLY reference MeFlow.Abstractions — NEVER Core/Persistence/Elsa/Hub)
```

Before finalizing any `.csproj` change, verify dependency direction so plugins remain portable between Cloud Hub and `meflow-node`.

## 2. Multi-Tenant EF Core 10 & Multi-Provider Rules

1. **Tenant Scoping**:
   - All tenant-owned entities (`MEZON_BOTS`, `NODES`, `CREDENTIALS`, `APPROVALS`, `JOBS`, `CHECKPOINTS`, `AUDIT_LOGS`) MUST implement `ITenantScoped { Guid TenantId { get; } }`.
   - `MeFlowDbContext` MUST apply Global Query Filters (`e => e.TenantId == _tenantContext.TenantId`) for every `ITenantScoped` entity.
   - Override `SaveChangesAsync` to auto-assign `TenantId` from `ITenantContext` on `EntityState.Added` and reject cross-tenant modification attempts.
   - Any system-level bypass (`IgnoreQueryFilters()`) is restricted to explicitly named authentication/bootstrap resolvers (e.g., resolving `NodeToken` hash or `TenantClanBindings` before `ITenantContext` is hydrated) and MUST be covered by dedicated unit/integration tests.
2. **Multi-Provider Support**:
   - Support **PostgreSQL (`Npgsql`)** (default SaaS), **Azure SQL (`SqlServer`)**, and **SQLite (WAL mode)** (self-host / fast local tests).
   - Never hardcode provider-specific SQL in shared `Core` queries. Isolate provider tuning (such as Postgres `JSONB` / `FOR UPDATE SKIP LOCKED` or SQLite `PRAGMA journal_mode=WAL`) behind provider-specific configuration or repository abstractions.
3. **Optimistic Concurrency**:
   - Entities with state transitions (`APPROVALS`, `JOBS`) MUST carry a concurrency token (`row_version`) enforced in atomic updates.

## 3. Secrets Vault, Outbox, Idempotency & Telemetry

- **Encrypted CredentialVault**: Encrypt secrets (`BYO BotToken`, `API Keys`, `IMAP/DB` strings) per-tenant using ASP.NET Core Data Protection (or KMS). Never return plaintext secrets in API responses, DTOs, or structured logs.
- **Transactional Outbox & Idempotency**: Persist outbox messages in the same DB transaction as domain state transitions. Deduplicate inbound chat events and outbound job dispatches via `IdempotencyKey` (DB unique constraint + Redis distributed lock when multi-replica is enabled).
- **OpenTelemetry (`NFR-5`)**: Attach `tenant_id`, `workflow_instance_id`, `correlation_id`, and `node_id` (when applicable) to `Activity` tags and log scopes for OTLP export.

## Verification

- Run `dotnet build` and `dotnet test` (covering `MeFlow.UnitTests` and `MeFlow.IntegrationTests`).
- Verify `src/Plugins/*/*.csproj` contain no forbidden `<ProjectReference>` entries.
- Confirm every newly added `ITenantScoped` entity has a cross-tenant isolation test proving Tenant A cannot read or mutate Tenant B records.
