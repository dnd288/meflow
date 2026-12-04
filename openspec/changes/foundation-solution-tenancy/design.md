# Design: Foundation .NET 10 Solution, Multi-Provider EF Core 10 & Tenant Isolation

## Context

See [proposal.md](proposal.md) (**Why**) for motivation and scope boundaries. This design establishes the foundational `.NET 10` runtime, persistence, security, and observability contracts defined in [docs/architecture.md](../../../../docs/architecture.md) (Sections 2, 3.1, and 5) and complements the existing Archify topology and ERD artifacts ([system-topology.html](../../../../docs/diagrams/system-topology.html), [database-schema.html](../../../../docs/diagrams/database-schema.html)).

The repository currently holds product specifications, architecture documentation, and skill definitions, with zero `.NET` projects yet scaffolded. All runtime components for Mezon (`#2`), Elsa Workflows (`#3`), Edge Node (`#4`), Blazor Portal (`#5`), and Core Plugins (`#6`) depend on this foundation.

## Goals / Non-Goals

**Goals:**
- Provide a compiling, strictly layered `.NET 10` solution (`MeFlow.slnx`) with automated build-time and test-time guardrails against cyclic dependencies and plugin leakage.
- Enforce fail-closed multi-tenant isolation (`NFR-1`) at both EF Core query-filter and `SaveChangesAsync` write boundaries, leaving no accidental cross-tenant escape hatches.
- Deliver equivalent schema, transactional outbox, idempotency, and optimistic concurrency semantics across PostgreSQL, Azure SQL, and SQLite (WAL) with deterministic offline unit tests and Testcontainers PostgreSQL integration verification.
- Ensure per-tenant cryptographic isolation in `CredentialVault` with a clean path to future KMS key-wrapping without rewriting domain entities.
- Establish zero-overhead, secret-safe OpenTelemetry correlation (`NFR-5`) across HTTP requests and asynchronous outbox dispatchers.

**Non-Goals:**
- Implementing Mezon SDK connection pooling, Elsa workflow definitions/sandboxing, SignalR hub gateways, or full Blazor WASM pages (each has its own Phase 1 OpenSpec change).
- Replacing Data Protection key storage with Azure Key Vault / HashiCorp Vault KMS in Phase 1 (only configuration seams are laid now).
- Implementing multi-replica Redis backplanes or distributed locking (Phase 2/3).

## Decisions

### 1. `.NET 10` Solution Layout (`MeFlow.slnx`) & Central Build Configuration

Adopt the modern XML solution format (`MeFlow.slnx`), `Directory.Build.props`, and `Directory.Packages.props` (Central Package Management) at the repository root. Enforce `TargetFramework=net10.0`, `Nullable=enable`, `ImplicitUsings=enable`, and `TreatWarningsAsErrors=true` globally.

Exact acyclic dependency DAG:

```text
src/MeFlow.Abstractions       --> (zero internal project references)
src/MeFlow.Protocol           --> MeFlow.Abstractions
src/MeFlow.Mezon              --> MeFlow.Abstractions, MeFlow.Protocol
src/MeFlow.Core               --> MeFlow.Abstractions, MeFlow.Protocol
src/MeFlow.Persistence        --> MeFlow.Core, MeFlow.Abstractions
src/MeFlow.Workflows.Elsa     --> MeFlow.Core, MeFlow.Abstractions, MeFlow.Protocol
src/MeFlow.Hub                --> MeFlow.Core, MeFlow.Persistence, MeFlow.Mezon,
                                  MeFlow.Workflows.Elsa, MeFlow.Protocol, MeFlow.Abstractions
                                  (+ static hosting of MeFlow.Web.Client)
src/MeFlow.Node               --> MeFlow.Abstractions, MeFlow.Protocol
src/MeFlow.Web.Client         --> MeFlow.Protocol
src/Plugins/*                 --> MeFlow.Abstractions ONLY (never Core/Persistence/Mezon/Elsa/Hub)
tests/MeFlow.UnitTests        --> Abstractions, Protocol, Mezon, Core, Persistence, Workflows.Elsa, Hub
tests/MeFlow.IntegrationTests --> Core, Persistence, Hub, Protocol, Abstractions
```

- **Rationale**: Keeps `src/Plugins/*` and `MeFlow.Node` cleanly decoupled from server-only infrastructure (`MeFlow.Persistence`, `MeFlow.Workflows.Elsa`, `MeFlow.Hub`), enabling plugins to execute identically on Cloud Hub or `meflow-node`.
- **Enforcement**: A dedicated architectural unit test in `MeFlow.UnitTests` parses `<ProjectReference>` elements across all `.csproj` files in `src/`, failing if any cycle exists, any disallowed layer dependency is added, or any `src/Plugins/*` project references anything other than `MeFlow.Abstractions`.
- **Alternatives Considered**: Relying solely on code review conventions (rejected—too brittle across rapid multi-agent/contributor development). Placing plugin contracts directly in `MeFlow.Core` (rejected—would drag server dependencies into `MeFlow.Node` and plugins).

### 2. EF Core 10 Domain Schema & Foundation Reliability Tables

Implement all 9 entities defined in [database-schema.erd.json](../../../../docs/diagrams/database-schema.erd.json):
- `TENANTS` (root tenant catalog; intentionally does **not** implement `ITenantScoped`).
- `TENANT_USERS`, `MEZON_BOTS`, `NODES`, `CREDENTIALS`, `AUDIT_LOGS`, `CHECKPOINTS`, `APPROVALS`, `JOBS` (all 8 implement `ITenantScoped { Guid TenantId { get; } }`).

Augment the baseline schema with two foundation reliability entities (both implementing `ITenantScoped`) and two schema hardening adjustments:
1. **`OUTBOX_MESSAGES`**: `id`, `tenant_id`, `message_type`, `payload`, `correlation_id`, `traceparent`, `idempotency_key`, `status`, `attempts`, `available_at`, `processed_at`, `last_error`, `created_at`, `row_version`.
2. **`IDEMPOTENCY_RECORDS`**: `id`, `tenant_id`, `scope`, `idempotency_key`, `status`, `response_hash`, `expires_at`, `created_at` with unique index on `(tenant_id, scope, idempotency_key)`.
3. **Explicit Concurrency Token on `JOBS`**: Add integer `row_version` alongside `APPROVALS.row_version` and `OUTBOX_MESSAGES.row_version` (per `.agents/skills/meflow-dotnet-architecture/SKILL.md`).
4. **Tenant-Scoped Uniqueness & Composite Indexes**:
   - Scope `JOBS` uniqueness to `(tenant_id, idempotency_key)` rather than a global unique index on `idempotency_key`, preventing Tenant A from probing or colliding with Tenant B's keys.
   - Add unique indexes on `TENANTS (slug)`, `NODES (token_hash)`, `CREDENTIALS (tenant_id, name)`, and composite `(tenant_id, status)` indexes on `APPROVALS`, `JOBS`, and `OUTBOX_MESSAGES`.

Note: Updating [database-schema.erd.json](../../../../docs/diagrams/database-schema.erd.json) and regenerating its dual-theme Archify SVGs/HTML belongs in the **Implementation PR** (`Closes #1`) so Proposal PR #1 touches only `openspec/changes/foundation-solution-tenancy/**`.

### 3. Fail-Closed `ITenantContext` & `MeFlowDbContext` Isolation

- **Scoped Context Contract (`ITenantContext` & `ITenantContextSetter`)**:
  - `ITenantContext` exposes `Guid TenantId { get; }`, `bool HasTenant { get; }`, `string? ActorId { get; }`, `string? CorrelationId { get; }`, `string? WorkflowInstanceId { get; }`, and `string? NodeId { get; }`.
  - `ITenantContextSetter` provides `IDisposable BeginScope(TenantScope scope)` with restore-on-dispose semantics for HTTP middleware, outbox workers, and integration tests.
  - Accessing `TenantId` or writing/querying tenant-scoped entities when `!HasTenant` fails closed (`HasTenant == false` yields zero rows on read queries; `SaveChangesAsync` throws `TenantContextMissingException`).
- **EF Core Global Query Filters**:
  - Applied programmatically across every entity type implementing `ITenantScoped` during `OnModelCreating`: `e => _tenantContext.HasTenant && e.TenantId == _tenantContext.TenantId`.
- **Write Guard in `SaveChangesAsync` / `SaveChanges`**:
  - If any `ITenantScoped` entry is `Added`, `Modified`, or `Deleted` while `!_tenantContext.HasTenant`, throw `TenantContextMissingException`.
  - On `Added`: if `TenantId == Guid.Empty`, stamp `_tenantContext.TenantId`; if `TenantId != _tenantContext.TenantId`, throw `TenantIsolationViolationException`.
  - On `Modified` or `Deleted`: verify both `entry.OriginalValues[nameof(ITenantScoped.TenantId)]` and `entry.CurrentValues[nameof(ITenantScoped.TenantId)]` equal `_tenantContext.TenantId`; otherwise throw `TenantIsolationViolationException`.
- **Bounded Bootstrap Lookups (`ITenantBootstrapResolver`)**:
  - Pre-authentication flows (resolving `TenantId` from a tenant `slug`, `NodeToken` SHA-256 `token_hash`, or `TenantClanBindings` `clan_id`) are isolated inside a dedicated `ITenantBootstrapResolver` service in `MeFlow.Persistence`.
  - Only `ITenantBootstrapResolver` may call `IgnoreQueryFilters()`, and its return DTOs expose only minimal identity/capability fields (`TenantId`, `NodeId`, `AllowedCapabilities`, `BotMode`)—never secrets or domain payloads.
  - A static inspection unit test verifies that no other type in `src/` calls `IgnoreQueryFilters()`.

- **Alternatives Considered**: Relying solely on repository `Where(x => x.TenantId == ...)` predicates (rejected—easy to omit on future queries and breaks fail-closed guarantees).

### 4. Multi-Provider EF Core 10 Strategy (PostgreSQL, Azure SQL, SQLite WAL)

Configure provider selection via `Database:Provider` (`PostgreSql` | `SqlServer` | `Sqlite`) and `ConnectionStrings:DefaultConnection`.

- **Provider Isolation**:
  - Zero provider-specific SQL in `MeFlow.Core`.
  - Provider-specific JSON column mapping (`jsonb` on PostgreSQL, `nvarchar(max)` on Azure SQL, `TEXT` on SQLite) is encapsulated in a shared EF Core model-configuration extension in `MeFlow.Persistence`.
- **Portable Optimistic Concurrency**:
  - Use an explicit integer `row_version` (`[ConcurrencyCheck]` / `.IsConcurrencyToken()`) initialized to `1` and incremented explicitly (`row_version + 1`) on every state transition rather than PostgreSQL `xmin` or SQL Server `rowversion`/`timestamp`.
  - **Rationale**: Ensures identical optimistic concurrency semantics and test assertions across PostgreSQL, Azure SQL, and SQLite.
- **SQLite WAL Interceptor**:
  - Register a `DbConnectionInterceptor` for the SQLite provider that executes `PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON; PRAGMA busy_timeout=5000;` on every connection open, preventing transient write-lock failures and ensuring foreign-key enforcement.
- **Single-Assembly Provider Migrations via Thin Derived Contexts**:
  - Keep `MeFlow.slnx` aligned with the 9-project blueprint by placing three thin derived `DbContext` subclasses (`PostgreSqlMeFlowDbContext`, `SqlServerMeFlowDbContext`, `SqliteMeFlowDbContext`) inside `MeFlow.Persistence` under `Migrations/{PostgreSql,SqlServer,Sqlite}`, all delegating entity mapping to the shared `MeFlowDbContext` model builder.
  - **Alternatives Considered**: Creating three separate `MeFlow.Persistence.*` assemblies (rejected—adds project sprawl to `MeFlow.slnx` before Phase 2/3) or single-snapshot migrations (rejected—provider column types like `jsonb` vs `nvarchar(max)` vs `TEXT` diverge in EF Core snapshots).
- **Verification Matrix**:
  - Default `dotnet test` executes live tests against **SQLite (WAL)** and **PostgreSQL (Testcontainers)**.
  - Azure SQL is verified in default CI via EF Core model validation, `GenerateCreateScript()` idempotent DDL checks, and migration snapshot parity tests, plus opt-in live SQL Server Testcontainers tests tagged `[Trait("Provider", "SqlServer")]`.

### 5. Transactional Outbox & `IdempotencyService`

- **`IOutboxWriter`**:
  - Appends an `OutboxMessage` to the active `MeFlowDbContext` instance inside the caller's transaction, capturing `TenantId`, `CorrelationId`, active W3C `Activity.Current?.Id` (`traceparent`), `MessageType`, serialized JSON `Payload`, and optional `IdempotencyKey`.
  - Guaranteed atomic rollback whenever the surrounding transaction rolls back.
- **`OutboxDispatcher` (`BackgroundService`)**:
  - Polls due messages (`Status == Pending && AvailableAt <= UtcNow`).
  - Claims a batch via a small provider-specific claim strategy: PostgreSQL uses `FOR UPDATE SKIP LOCKED` inside a short transaction; SQLite/Azure SQL use optimistic `row_version` transitions (`Pending -> Processing`).
  - For each claimed message, opens a scoped `ITenantContext` for `message.TenantId` and restores/links `ActivityContext` from `message.TraceParent`, invokes registered `IOutboxMessageHandler` implementations, and transitions to `Processed` or increments `Attempts` with bounded exponential backoff (`DeadLettered` once `Attempts >= MaxAttempts`, recording sanitized failure text).
- **`IdempotencyService`**:
  - Attempts to acquire `(TenantId, Scope, IdempotencyKey)` within the tenant's DB scope.
  - Handles concurrent races by translating provider-specific unique-constraint error codes (PostgreSQL `23505`, SQL Server `2601`/`2627`, SQLite `19`) into a deterministic `Duplicate` outcome inside `MeFlow.Persistence`.
  - Records whose `ExpiresAt <= UtcNow` are purged or atomically reclaimed so expired keys permit re-execution.

### 6. Per-Tenant Encrypted `CredentialVault` & Metadata API

- **Cryptographic Tenant Chaining**:
  - Back `ICredentialVault` with ASP.NET Core `IDataProtectionProvider`.
  - Derive per-tenant protectors via purpose chaining: `dataProtectionProvider.CreateProtector("MeFlow.CredentialVault.v1").CreateProtector($"tenant:{tenantId:D}")`.
  - **Rationale**: Even if an attacker or bug copied `ciphertext` bytes from Tenant A's row to Tenant B's row, Tenant B's protector cannot unprotect the payload (`CryptographicException`).
  - Persist Data Protection keys to a configurable path/store (`DataProtection:KeyRingPath` for local/container volumes, pluggable to KMS/DB later) with explicit key-isolation configuration.
- **Strict Separation of Metadata vs. Secret Retrieval**:
  - Public repository/API DTO (`CredentialMetadataDto`) exposes only `Id`, `Name`, `Provider`, `CreatedAt`, and `UpdatedAt`.
  - Internal `GetDecryptedSecretAsync(Guid credentialId, CancellationToken ct)` is strictly internal to trusted backend services (`ICredentialVault`) and is never bound to HTTP responses.
- **Minimal `/api/credentials` Endpoints & Auth/RBAC Seam**:
  - Expose minimal authenticated endpoints in `MeFlow.Hub` (`GET /api/credentials`, `GET /api/credentials/{id}`, `POST /api/credentials`, `PUT /api/credentials/{id}/rotate`, `DELETE /api/credentials/{id}`) to prove `NFR-1` + `FR-5.2` end-to-end.
  - Require authenticated principal carrying `tenant_id` claim (`ITenantContext` populated by tenant middleware) and workspace role policies: `Owner`/`Admin` for create/rotate/delete; `Owner`/`Admin`/`Builder` for metadata reads (`Approver`/`Viewer` receive `403 Forbidden`; unauthenticated requests receive `401 Unauthorized`; cross-tenant IDs return `404 Not Found`).
  - Because Mezon OAuth2 login lands in a later change, `MeFlow.Hub` configures standard ASP.NET Core JWT/Cookie/Policy seams testable via `WebApplicationFactory` test authentication schemes.
- **Secret Redaction**:
  - Catch `CryptographicException` in `CredentialVault` and throw `CredentialDecryptionException` carrying only `CredentialId` and `TenantId`.
  - Ensure request validation `ProblemDetails` and structured error logs strip or omit `SecretValue` / `Ciphertext`.

### 7. OpenTelemetry Baseline & Correlation Instrumentation

- **Shared Telemetry Constants in `MeFlow.Abstractions`**:
  - Define canonical tag constants (`tenant_id`, `workflow_instance_id`, `correlation_id`, `node_id`) and the `ActivitySource("MeFlow")` name in `MeFlow.Abstractions` so both `MeFlow.Hub`, `MeFlow.Core`, `MeFlow.Node`, and plugins reference identical telemetry semantics without extra project references.
- **HTTP Middleware & Scope Enrichment**:
  - Correlation middleware in `MeFlow.Hub` resolves or validates `X-Correlation-Id` (or generates a new ULID/GUID), populates `ITenantContext.CorrelationId`, tags `Activity.Current` with non-empty canonical tags, and wraps the request in `ILogger.BeginScope` containing those non-null tags.
- **Configurable OTLP Export**:
  - Wire `OpenTelemetry.Extensions.Hosting` with `AspNetCore`, `HttpClient`, and `MeFlow` activity/log instrumentation.
  - Register the OTLP exporter only when `OTEL_EXPORTER_OTLP_ENDPOINT` or `Observability:OtlpEndpoint` is non-empty, guaranteeing clean startup and zero failed export errors in offline/local environments.
- **Telemetry Sanitization**:
  - Configure ASP.NET Core / HTTP instrumentation filters to exclude `Authorization`, `Cookie`, and `Set-Cookie` headers and avoid tagging credential payloads or node tokens.

## Risks / Trade-offs

- **[Data Protection key loss across container restarts renders stored secrets unreadable]** → Support configurable persistent key-ring directory (`DataProtection:KeyRingPath`) and document volume mounting + future KMS wrapping (`ConfigureKeyProtection`).
- **[Future contributors call `IgnoreQueryFilters()` outside bootstrap paths]** → Isolate all allowed calls behind `ITenantBootstrapResolver` and enforce via an automated source/IL check in `MeFlow.UnitTests`.
- **[SQLite concurrent write contention under parallel tests or outbox polling]** → Enable WAL mode (`PRAGMA journal_mode=WAL`), `busy_timeout=5000`, and `row_version` optimistic claims; keep PostgreSQL as the default SaaS production target.
- **[Three provider migration snapshots drift out of sync]** → Share a single `MeFlowDbContext` entity configuration across all three derived contexts and run an automated snapshot parity test across `PostgreSql`, `SqlServer`, and `Sqlite`.
- **[Foundation scope creeps into Mezon/Elsa/Node features]** → Keep `MeFlow.Mezon`, `MeFlow.Workflows.Elsa`, `MeFlow.Node`, and `MeFlow.Web.Client` as minimal compiling skeletons in this change, leaving runtime logic to `#2`–`#5`.

## Migration Plan

- This is a greenfield `.NET 10` schema initialization; no pre-existing production database requires data migration.
- Initial schema deployment runs `dotnet ef database update` targeting the active derived `DbContext` (`PostgreSqlMeFlowDbContext`, `SqlServerMeFlowDbContext`, or `SqliteMeFlowDbContext`), or idempotent SQL scripts generated via `dotnet ef migrations script --idempotent`.
- **Rollback**: Because no prior schema exists, rollback drops the newly created schema (`dotnet ef database drop`) or reverts the single initial migration cleanly.
