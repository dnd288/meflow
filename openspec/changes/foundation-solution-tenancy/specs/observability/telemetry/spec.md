# Spec Delta: observability/telemetry

## Purpose

Defines standard distributed tracing and structured logging correlation tags, asynchronous context propagation, configurable OTLP export, and secret exclusion across all MeFlow services and workers.

## ADDED Requirements

### Requirement: Standard correlation tags on traces and structured logs
The system SHALL attach canonical non-empty correlation attributes (`tenant_id`, `correlation_id`, `workflow_instance_id`, and `node_id` when present) to distributed trace activities and structured logging scopes.

#### Scenario: Inbound tenant-scoped operation populates tenant and correlation attributes
- **GIVEN** an authenticated request or tenant-scoped operation executing under Tenant A with correlation identifier `corr-123`
- **WHEN** the operation creates traces and structured log entries
- **THEN** both trace activities and log scopes include `tenant_id` equal to Tenant A's identifier and `correlation_id` equal to `corr-123`

#### Scenario: Workflow and edge-node operation includes workflow instance and node attributes
- **GIVEN** an operation executing with an active workflow instance identifier `wf-456` and edge node identifier `node-789`
- **WHEN** telemetry instrumentation records trace activities and log entries
- **THEN** `workflow_instance_id` equals `wf-456` and `node_id` equals `node-789` alongside `tenant_id` and `correlation_id`

#### Scenario: Absent optional attributes are omitted cleanly without stale leakage
- **GIVEN** an operation with no workflow instance or edge node context following an earlier operation that had both
- **WHEN** the subsequent operation emits traces and log entries
- **THEN** `workflow_instance_id` and `node_id` are absent or unset and no stale values leak from the prior operation

### Requirement: Correlation and trace context propagation across asynchronous boundaries
The system SHALL persist originating trace context and correlation metadata across transactional outbox queues and restore the parent trace linkage and tenant scope during asynchronous dispatch.

#### Scenario: Outbox message dispatch continues originating trace and tenant scope
- **GIVEN** an outbox message enqueued under Tenant A with correlation identifier `corr-999` and an active W3C trace context
- **WHEN** the outbox dispatcher processes the message asynchronously in a background worker
- **THEN** the dispatch activity links to or parents from the originating trace context and restores both `tenant_id` and `correlation_id` on emitted spans and logs

### Requirement: Configurable OTLP export with resilient local fallback
The system SHALL enable OTLP telemetry export when an OTLP endpoint is configured and MUST start and process requests cleanly when no OTLP endpoint is configured.

#### Scenario: Startup with configured OTLP endpoint enables OTLP exporter
- **GIVEN** the host starts with a configured OTLP endpoint environment variable or configuration key
- **WHEN** the observability pipeline initializes
- **THEN** trace and log pipelines register OTLP export targeting the configured endpoint without startup errors

#### Scenario: Startup without OTLP endpoint operates normally without failing requests
- **GIVEN** the host starts with no OTLP endpoint configured
- **WHEN** tenant-scoped API requests and background outbox jobs execute
- **THEN** telemetry instrumentation records local trace/log scopes cleanly without throwing connection errors or failing requests

### Requirement: Sensitive data exclusion from telemetry output
The system SHALL exclude credential plaintexts, ciphertexts, node bearer tokens, and raw authorization or cookie headers from exported trace attributes, span events, and structured log output.

#### Scenario: Credential or token operation emits correlation tags without secret values
- **GIVEN** an operation storing, rotating, or using a tenant credential secret or node bearer token
- **WHEN** spans and structured logs are recorded
- **THEN** `tenant_id` and `correlation_id` are emitted while secret values and raw tokens never appear in any telemetry field

#### Scenario: Failed authenticated request excludes raw authorization header from telemetry
- **GIVEN** an HTTP request carrying an `Authorization` bearer header or `Cookie` header that fails authorization or validation
- **WHEN** ASP.NET Core HTTP instrumentation and error logging record the failure
- **THEN** raw header secrets are omitted from span tags and structured log payloads
