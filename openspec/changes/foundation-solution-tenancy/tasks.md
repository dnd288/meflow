# Tasks: foundation-solution-tenancy

## 1. Solution Skeleton, Build Defaults & Architecture Guard

- [ ] 1.1 Create `Directory.Build.props` (`net10.0`, nullable reference types, implicit usings, `TreatWarningsAsErrors=true`) and `Directory.Packages.props` with Central Package Management versions, and verify `dotnet restore` succeeds cleanly.
- [ ] 1.2 Scaffold `MeFlow.slnx` containing all 9 `src/` projects (`Abstractions`, `Protocol`, `Mezon`, `Core`, `Persistence`, `Workflows.Elsa`, `Hub`, `Node`, `Web.Client`) and 2 `tests/` projects (`MeFlow.UnitTests`, `MeFlow.IntegrationTests`), and verify `dotnet build` compiles all projects with zero warnings or errors.
- [ ] 1.3 Define core abstractions (`ITenantScoped`, `ITenantContext`, `ITenantContextSetter`, `IMeFlowPlugin` contracts, and `MeFlowTelemetry` `ActivitySource` + canonical tag constants) in `src/MeFlow.Abstractions` and shared protocol placeholder DTOs in `src/MeFlow.Protocol`, verifying `MeFlow.Abstractions` compiles with zero internal project references.
- [ ] 1.4 Add architectural DAG unit tests in `tests/MeFlow.UnitTests` that parse `.csproj` `<ProjectReference>` elements across `src/` to verify an acyclic graph and enforce that any project under `src/Plugins/*` references only `MeFlow.Abstractions`, and verify `dotnet test --filter ArchitectureDagTests` passes (including negative fixture checks).

## 2. Tenant Context, Domain Entities & Multi-Provider EF Core 10 Persistence

- [ ] 2.1 Implement scoped `ITenantContext` / `ITenantContextSetter` (`HasTenant`, `BeginScope(...)`, restore-on-dispose) and domain exceptions (`TenantContextMissingException`, `TenantIsolationViolationException`) in `src/MeFlow.Core`, verifying async scope nesting and fail-closed defaults via `MeFlow.UnitTests`.
- [ ] 2.2 Define all 9 baseline ERD entities (`Tenant`, `TenantUser`, `MezonBot`, `Node`, `Credential`, `AuditLog`, `Checkpoint`, `Approval`, `Job`) plus `OutboxMessage` and `IdempotencyRecord` in `src/MeFlow.Core`, ensuring all business entities implement `ITenantScoped` and stateful entities (`Approval`, `Job`, `OutboxMessage`) carry integer `RowVersion`, verified via unit assertions on entity metadata.
- [ ] 2.3 Implement `MeFlowDbContext` in `src/MeFlow.Persistence` with Global Query Filters (`HasTenant && TenantId == _tenantContext.TenantId`), fail-closed `SaveChanges`/`SaveChangesAsync` tenant stamping and cross-tenant write/delete guards, and `ITenantBootstrapResolver` as the sole audited `IgnoreQueryFilters()` caller, verified via unit tests covering read filtering, missing-tenant failures, cross-tenant rejection, and static `IgnoreQueryFilters()` call-site inspection.
- [ ] 2.4 Configure multi-provider EF Core 10 registration (`Database:Provider` = `PostgreSql` | `SqlServer` | `Sqlite`), provider-isolated JSON column mappings, explicit `RowVersion` concurrency tokens, and SQLite `DbConnectionInterceptor` (`PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON; PRAGMA busy_timeout=5000;`), verified via `MeFlow.UnitTests` confirming SQLite WAL pragma execution and provider model configuration.
- [ ] 2.5 Generate initial EF Core 10 migrations via thin derived contexts (`PostgreSqlMeFlowDbContext`, `SqlServerMeFlowDbContext`, `SqliteMeFlowDbContext`) under `src/MeFlow.Persistence/Migrations/{PostgreSql,SqlServer,Sqlite}`, and verify via unit test that Azure SQL `GenerateCreateScript()` executes cleanly and all three model snapshots match `MeFlowDbContext` with zero pending model changes.
- [ ] 2.6 Add `MeFlow.IntegrationTests` executing against live SQLite (WAL) and live PostgreSQL (Testcontainers) to verify tenant read/write isolation, `ITenantBootstrapResolver` lookups, composite indexes, and `RowVersion` optimistic concurrency conflicts, confirming `dotnet test --filter TenantPersistenceIntegrationTests` passes.

## 3. Transactional Outbox & Tenant-Scoped Idempotency

- [ ] 3.1 Implement `IOutboxWriter` in `src/MeFlow.Core` / `src/MeFlow.Persistence` to persist `OutboxMessage` entries within the active database transaction alongside `TenantId`, `CorrelationId`, and active `traceparent`, verified via unit and SQLite transaction tests confirming atomic commit and rollback semantics.
- [ ] 3.2 Implement `OutboxDispatcher` background service with provider-aware batch claiming (`FOR UPDATE SKIP LOCKED` on PostgreSQL, `RowVersion` optimistic claim on SQLite/Azure SQL), scoped tenant and OTel context restoration, handler dispatch, exponential backoff retry, and `DeadLettered` transition after max attempts, verified via unit and Testcontainers PostgreSQL integration tests.
- [ ] 3.3 Implement `IdempotencyService` in `src/MeFlow.Core` / `src/MeFlow.Persistence` enforcing `(TenantId, Scope, IdempotencyKey)` uniqueness across providers (mapping PostgreSQL `23505`, SQL Server `2601`/`2627`, SQLite `19`) and supporting TTL expiration reclamation, verified via unit tests covering duplicate suppression, multi-tenant key isolation, and expired key re-acquisition.
- [ ] 3.4 Add `MeFlow.IntegrationTests` for concurrent outbox worker dispatch and concurrent duplicate idempotency requests against Testcontainers PostgreSQL and SQLite (WAL), verifying zero duplicate executions and clean retry/dead-letter state transitions via `dotnet test --filter OutboxAndIdempotencyTests`.

## 4. Per-Tenant Encrypted Secrets Vault & Metadata API

- [ ] 4.1 Implement `ICredentialVault` backed by ASP.NET Core Data Protection using tenant-chained purpose strings (`MeFlow.CredentialVault.v1` + `tenant:{TenantId:D}`), configurable key-ring persistence (`DataProtection:KeyRingPath`), per-tenant unique credential names, and rotation/deletion support, verified via unit tests proving round-trip encryption, absence of plaintext in DB bytes, and cross-tenant ciphertext decryption failure.
- [ ] 4.2 Enforce metadata-only DTO contracts (`CredentialMetadataDto`), sanitized `CredentialDecryptionException` handling, and diagnostic redaction helpers so neither plaintext secrets nor raw ciphertext appear in logs, exceptions, or validation payloads, verified via log-capture unit tests.
- [ ] 4.3 Add minimal `/api/credentials` endpoints (`GET`, `GET /{id}`, `POST`, `PUT /{id}/rotate`, `DELETE /{id}`) in `src/MeFlow.Hub` with authenticated `tenant_id` claim resolution, workspace role authorization policies (`Owner`/`Admin` write, `Owner`/`Admin`/`Builder` read), and redacted `ProblemDetails` errors, verified via `WebApplicationFactory` integration tests.
- [ ] 4.4 Verify fail-closed authorization (`401 Unauthorized` unauthenticated, `403 Forbidden` for `Viewer`/`Approver`, `404 Not Found` for cross-tenant credential IDs) and zero secret leakage in HTTP bodies/logs by running `dotnet test --filter CredentialVaultTests`.

## 5. OpenTelemetry Baseline & Correlation Instrumentation

- [ ] 5.1 Implement `MeFlowTelemetry` enrichment helpers in `src/MeFlow.Abstractions` / `src/MeFlow.Core` to tag `Activity.Current` and open `ILogger.BeginScope` dictionaries with canonical non-empty keys (`tenant_id`, `correlation_id`, `workflow_instance_id`, `node_id`) without stale cross-request leakage, verified via `ActivityListener` and captured logger scope unit tests.
- [ ] 5.2 Wire `MeFlow.Hub` correlation middleware (`X-Correlation-Id`), OpenTelemetry SDK tracing/logging pipelines (`AspNetCore`, `HttpClient`, `MeFlow`), optional OTLP exporter registration (`OTEL_EXPORTER_OTLP_ENDPOINT` / `Observability:OtlpEndpoint`), header scrubbing (`Authorization`, `Cookie`, `Set-Cookie`), and `OutboxDispatcher` `traceparent` link/parent restoration, verified via `InMemoryExporter` integration tests.
- [ ] 5.3 Add integration tests verifying clean host startup without an OTLP endpoint, OTLP exporter activation when configured, end-to-end `OutboxDispatcher` trace/tenant propagation, and zero secret/header leakage in exported spans and logs via `dotnet test --filter TelemetryTests`.

## 6. Diagram Sync, Documentation & Final Integration Verification

- [ ] 6.1 Update `docs/diagrams/database-schema.erd.json` to add `OUTBOX_MESSAGES`, `IDEMPOTENCY_RECORDS`, `JOBS.row_version`, and `(tenant_id, idempotency_key)` scoping, regenerate dual-theme SVGs and HTML using the `archify` skill, and verify `docs/diagrams/database-schema-light.svg`, `database-schema-dark.svg`, and `database-schema.html` render cleanly with zero Mermaid code blocks.
- [ ] 6.2 Document database provider switching (`PostgreSql`, `SqlServer`, `Sqlite`), Data Protection key-ring configuration, and OpenTelemetry OTLP environment variables in `README.md` or `docs/architecture.md`, and verify documented commands/settings match `appsettings.json` keys.
- [ ] 6.3 Run the full verification gate (`dotnet build`, `dotnet test`, `npx --yes @fission-ai/openspec@latest validate --all --strict`, and `meflow-verify-security` NFR-1..NFR-6 audit) and confirm all builds, Unit tests, Testcontainers Integration tests, and OpenSpec validations pass cleanly.

## Workflow follow-up

- Open Implementation PR (`Closes #1`) once all tracked tasks above are implemented and checked off (`[x]`).
- After merge, archive this change (`npx --yes @fission-ai/openspec@latest archive foundation-solution-tenancy`) so delta specs merge into `openspec/specs/` and verify `openspec validate --all`.
- Transition GitHub Issue `#1` label to `openspec:archived` and check off `- [x] #1` on Epic `#7`.
