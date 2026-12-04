# Spec Delta: tenancy/tenant-isolation

## Purpose

Guarantees strict per-tenant data isolation, fail-closed persistence boundaries, multi-provider schema parity, optimistic concurrency, transactional outbox delivery, idempotency, and acyclic plugin module boundaries across the MeFlow platform.

## ADDED Requirements

### Requirement: Strict tenant-scoped read isolation
The system SHALL restrict every standard read query against tenant-owned persisted collections to records matching the active tenant context, ensuring zero cross-tenant record disclosure.

#### Scenario: Tenant A queries tenant-owned records
- **GIVEN** persisted tenant-owned records belonging to both Tenant A and Tenant B
- **WHEN** an operation executes under Tenant A's active tenant context to list or query tenant-owned records
- **THEN** only records owned by Tenant A are returned and zero Tenant B records appear in the result

#### Scenario: Querying a known record identifier owned by another tenant
- **GIVEN** a record with identifier `R1` owned by Tenant B
- **WHEN** an operation under Tenant A's active tenant context queries for record `R1`
- **THEN** the system returns an empty or not-found result without revealing whether `R1` exists in another tenant

### Requirement: Fail-closed behavior when tenant context is missing
The system SHALL fail closed whenever no valid active tenant context is bound, returning zero tenant-owned rows on read queries and rejecting all writes to tenant-owned records.

#### Scenario: Read attempted without an active tenant context
- **GIVEN** persisted tenant-owned records exist in the database and no active tenant context is set
- **WHEN** a standard read query executes against a tenant-owned collection
- **THEN** the query returns zero records

#### Scenario: Write attempted without an active tenant context
- **GIVEN** no active tenant context is set
- **WHEN** an operation attempts to create, update, or delete a tenant-owned record
- **THEN** the system rejects the write with a missing-tenant-context error and commits zero changes to persistence

### Requirement: Automatic tenant assignment and cross-tenant write rejection
The system SHALL automatically stamp the active tenant identifier on newly created tenant-owned records and MUST reject any create, update, or delete attempt targeting or mutating another tenant's identifier.

#### Scenario: Creating a tenant-owned record stamps active tenant
- **GIVEN** an active tenant context for Tenant A
- **WHEN** a new tenant-owned record is created without an explicit tenant identifier
- **THEN** the system assigns Tenant A's identifier before persisting the record

#### Scenario: Creating a record with a mismatched tenant identifier is rejected
- **GIVEN** an active tenant context for Tenant A
- **WHEN** an operation attempts to create a record stamped with Tenant B's identifier
- **THEN** the system rejects the operation with a tenant isolation error and persists no record

#### Scenario: Updating another tenant's record is rejected
- **GIVEN** an existing record owned by Tenant B and an active tenant context for Tenant A
- **WHEN** an operation attempts to modify the Tenant B record or reassign a record's tenant identifier
- **THEN** the system rejects the mutation with a tenant isolation error and leaves persisted data unchanged

#### Scenario: Deleting another tenant's record is rejected
- **GIVEN** an existing record owned by Tenant B and an active tenant context for Tenant A
- **WHEN** an operation attempts to delete the Tenant B record
- **THEN** the system rejects the deletion with a tenant isolation error and preserves Tenant B's record

### Requirement: Explicitly scoped system bootstrap lookups
The system SHALL limit cross-tenant bootstrap queries to explicitly audited pre-authentication resolution paths and MUST return only minimal tenant and binding identity metadata required to establish the caller's tenant context.

#### Scenario: Resolving tenant context from a valid node token hash
- **GIVEN** an active edge node registered under Tenant A with a stored token hash
- **WHEN** the bootstrap resolver looks up that node token hash prior to tenant context initialization
- **THEN** it returns only the matching tenant identifier, node identifier, and allowed capabilities without exposing other tenants' records or secrets

#### Scenario: Resolving tenant context from a tenant slug or shared-bot clan binding
- **GIVEN** a registered tenant slug for Tenant A and a shared-bot clan binding mapped to Tenant A
- **WHEN** the bootstrap resolver queries by that slug or clan identifier
- **THEN** it returns only Tenant A's matching identity binding

#### Scenario: Unregistered bootstrap identifier returns no tenant context
- **GIVEN** an unknown tenant slug, unknown clan identifier, or unrecognized node token hash
- **WHEN** the bootstrap resolver executes a lookup
- **THEN** it returns no tenant context and creates no session or fallback tenant assignment

### Requirement: Multi-provider persistence parity
The system SHALL initialize schemas and enforce equivalent tenant isolation, uniqueness constraints, and persistence semantics across PostgreSQL, Azure SQL, and SQLite (with WAL journal mode enabled).

#### Scenario: Schema initialization and tenant isolation on PostgreSQL
- **GIVEN** a PostgreSQL database instance configured via the database provider setting
- **WHEN** migrations are applied and tenant-scoped read, write, and concurrency operations execute
- **THEN** all tables, indexes, and tenant isolation guarantees succeed cleanly

#### Scenario: Schema initialization with WAL mode and tenant isolation on SQLite
- **GIVEN** a SQLite database configured via the database provider setting
- **WHEN** connections open, migrations are applied, and tenant-scoped operations execute
- **THEN** SQLite operates in WAL journal mode with foreign keys enabled and enforces identical tenant isolation rules

#### Scenario: Schema and migration script validation for Azure SQL
- **GIVEN** an Azure SQL provider configuration
- **WHEN** the database model and idempotent SQL migration scripts are generated and validated
- **THEN** schema definitions, constraints, and column types compile cleanly with zero pending model drift

### Requirement: Optimistic concurrency control on stateful records
The system SHALL enforce explicit integer optimistic concurrency versioning on stateful workflow, approval, job, and outbox records so concurrent transitions never execute duplicate side effects.

#### Scenario: Concurrent transition on the same approval record
- **GIVEN** a persisted pending approval record at version `1` loaded concurrently by two competing operations
- **WHEN** the first operation transitions the record to processing and commits before the second operation commits
- **THEN** the first commit succeeds and increments the record version to `2`
- **AND** the second commit fails with a concurrency conflict without modifying persisted state

#### Scenario: Concurrent transition on the same job record
- **GIVEN** a queued job record at version `1` loaded concurrently by two dispatchers
- **WHEN** both dispatchers attempt to claim the job simultaneously
- **THEN** only one transition succeeds and increments the job version while the competing transition fails with a concurrency conflict

#### Scenario: Sequential transition with refreshed version succeeds
- **GIVEN** an approval or job record updated to version `2`
- **WHEN** a subsequent operation reloads the latest state at version `2` and commits a valid transition
- **THEN** the update succeeds and increments the record version to `3`

### Requirement: Tenant-scoped transactional outbox persistence and dispatch
The system SHALL persist outbox messages atomically within the same transaction as domain state changes and dispatch them asynchronously inside the originating tenant scope with bounded retries.

#### Scenario: Committed domain write atomically persists outbox message
- **GIVEN** an active tenant context for Tenant A
- **WHEN** a domain mutation and an associated outbox message are committed in one transaction
- **THEN** both the domain record and the queued outbox message for Tenant A are durably persisted together

#### Scenario: Rolled-back domain write persists no outbox message
- **GIVEN** an active tenant context for Tenant A
- **WHEN** a transaction containing a domain mutation and an outbox message fails and rolls back
- **THEN** neither the domain change nor the outbox message is persisted

#### Scenario: Dispatcher processes queued messages in originating tenant scope
- **GIVEN** pending outbox messages belonging to Tenant A and Tenant B
- **WHEN** the outbox dispatcher claims and processes a message belonging to Tenant A
- **THEN** the handler executes under Tenant A's active tenant context and transitions the message to processed upon completion

#### Scenario: Failed dispatch records failure and schedules retry without cross-tenant leakage
- **GIVEN** a queued outbox message whose handler throws a transient failure
- **WHEN** the dispatcher processes the message
- **THEN** it increments the attempt count, schedules a future retry timestamp (or dead-letters after reaching max attempts), and records sanitized error metadata under that tenant's scope only

### Requirement: Tenant-scoped idempotency deduplication
The system SHALL deduplicate repeated operations by `(tenant_id, scope, idempotency_key)` using persistent uniqueness checks and configurable time-to-live expiration.

#### Scenario: Duplicate operation with same key in same tenant is suppressed
- **GIVEN** Tenant A has already recorded an active idempotency entry for scope `approval.dispatch` and key `K1`
- **WHEN** Tenant A submits a duplicate operation with scope `approval.dispatch` and key `K1` before expiration
- **THEN** the system identifies the operation as a duplicate and suppresses re-execution

#### Scenario: Identical idempotency key submitted by two different tenants both execute
- **GIVEN** Tenant A has recorded an active idempotency entry for scope `webhook.ingest` and key `K1`
- **WHEN** Tenant B submits an operation with the same scope `webhook.ingest` and key `K1`
- **THEN** Tenant B's operation is accepted and executes independently without collision with Tenant A

#### Scenario: Expired idempotency record permits subsequent execution
- **GIVEN** an idempotency record for Tenant A whose expiration timestamp is in the past
- **WHEN** Tenant A submits a new operation with the same scope and idempotency key
- **THEN** the system allows execution and refreshes the idempotency record

### Requirement: Acyclic module boundaries and portable plugin contract
The system SHALL enforce an acyclic project dependency graph in which plugin modules depend exclusively on the shared plugin abstractions module and never on core, persistence, workflow engine, or host modules.

#### Scenario: Solution build verifies acyclic dependency graph
- **GIVEN** the complete solution project graph across contracts, protocol, Mezon, core, persistence, workflow integration, host, edge node, client portal, and test assemblies
- **WHEN** the solution builds and architectural dependency verification executes
- **THEN** all projects compile with zero dependency cycles and zero forbidden cross-layer references

#### Scenario: Plugin module referencing a forbidden module fails architectural verification
- **GIVEN** a plugin project under the plugins directory configured with a reference to core, persistence, workflow engine, or host modules
- **WHEN** the architectural boundary check runs
- **THEN** verification fails immediately and identifies the forbidden reference
