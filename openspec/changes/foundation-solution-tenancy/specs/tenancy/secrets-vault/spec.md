# Spec Delta: tenancy/secrets-vault

## Purpose

Provides per-tenant cryptographic encryption, lifecycle management, metadata-only retrieval, strict access control, and secret redaction for sensitive tenant credentials stored by MeFlow.

## ADDED Requirements

### Requirement: Per-tenant cryptographic isolation of stored secrets
The system SHALL encrypt every stored credential using tenant-bound cryptographic protection so secrets are never stored in plaintext and ciphertext cannot be decrypted under any other tenant's context.

#### Scenario: Storing and decrypting a credential within the same tenant
- **GIVEN** an active tenant context for Tenant A
- **WHEN** a credential named `github-pat` for provider `github` is stored and subsequently decrypted internally under Tenant A
- **THEN** the decrypted secret equals the original plaintext input

#### Scenario: Plaintext secret is never stored verbatim in persistence
- **GIVEN** a credential stored for Tenant A with plaintext secret `s3cr3t-value-123`
- **WHEN** the persisted credential record is inspected directly in the database
- **THEN** the stored ciphertext bytes are non-empty and do not contain the UTF-8 plaintext secret

#### Scenario: Cross-tenant decryption of copied ciphertext fails
- **GIVEN** encrypted credential ciphertext produced under Tenant A
- **WHEN** Tenant B attempts to decrypt that ciphertext under Tenant B's tenant context
- **THEN** decryption fails with a cryptographic or decryption error and reveals zero plaintext

### Requirement: Credential metadata uniqueness and lifecycle operations
The system SHALL enforce per-tenant unique credential names while supporting credential creation, secret rotation preserving identifier, and credential deletion.

#### Scenario: Rotating an existing credential updates ciphertext and preserves identity
- **GIVEN** an existing credential `C1` named `smtp-main` owned by Tenant A
- **WHEN** Tenant A rotates `C1` with a new plaintext secret
- **THEN** the credential keeps identifier `C1`, updates its ciphertext and update timestamp, and returns the rotated secret on internal decryption

#### Scenario: Duplicate credential name within same tenant is rejected
- **GIVEN** Tenant A already owns a credential named `slack-bot`
- **WHEN** Tenant A attempts to create another credential named `slack-bot`
- **THEN** the system rejects the duplicate creation with a conflict error

#### Scenario: Identical credential name in two different tenants succeeds
- **GIVEN** Tenant A already owns a credential named `slack-bot`
- **WHEN** Tenant B creates a credential named `slack-bot` under Tenant B's context
- **THEN** Tenant B's credential is created cleanly without conflict with Tenant A

#### Scenario: Deleting a credential removes access for subsequent lookups
- **GIVEN** an existing credential `C1` owned by Tenant A
- **WHEN** Tenant A deletes `C1` and subsequently queries or attempts to decrypt `C1`
- **THEN** the credential is no longer returned in metadata listings or decryptable

### Requirement: No plaintext secret exposure in API responses or metadata queries
The system SHALL return only non-sensitive metadata (`id`, `name`, `provider`, timestamps) from credential APIs and metadata queries and MUST never return plaintext secrets or raw ciphertext.

#### Scenario: Listing credentials returns metadata only
- **GIVEN** Tenant A has stored multiple credentials with secrets
- **WHEN** an authorized user lists or retrieves credential metadata via the API
- **THEN** the response contains identifier, name, provider, and timestamps only, with zero plaintext secret or ciphertext fields

#### Scenario: Creating or rotating a credential omits secret value and ciphertext from response
- **GIVEN** an authorized owner or admin submitting a credential creation or rotation request
- **WHEN** the HTTP API returns the `201 Created` or `200 OK` response payload
- **THEN** the response body includes only the created or updated metadata and never echoes the submitted secret or ciphertext

### Requirement: Secret redaction in logs and error responses
The system SHALL scrub or omit secret values and ciphertext from all diagnostic logs, exception messages, and HTTP error responses whenever vault or API errors occur.

#### Scenario: Decryption failure produces sanitized error and logs without secret data
- **GIVEN** a corrupted ciphertext or mismatched protection key for credential `C1`
- **WHEN** internal decryption fails and logs an error event
- **THEN** the raised error and emitted logs include only safe identifiers (`credentialId`, `tenantId`) and contain zero plaintext or base64/hex ciphertext

#### Scenario: Validation failure on credential submission omits submitted secret value
- **GIVEN** a credential creation payload containing a secret value alongside invalid metadata fields
- **WHEN** the API rejects the payload with `400 Bad Request`
- **THEN** the error response and diagnostic logs contain validation field messages only and never include the submitted secret

### Requirement: Fail-closed authorization and tenant checks for vault access
The system SHALL reject unauthenticated callers, enforce workspace role permissions on credential metadata endpoints, and isolate credential access strictly to the caller's authenticated tenant.

#### Scenario: Unauthenticated request to credential API is rejected
- **GIVEN** an HTTP request to `/api/credentials` without valid authentication credentials
- **WHEN** the endpoint processes the request
- **THEN** it rejects the request with `401 Unauthorized`

#### Scenario: Unauthorized workspace role cannot create, rotate, or delete credentials
- **GIVEN** an authenticated caller in Tenant A holding the `Viewer` or `Approver` role
- **WHEN** the caller attempts to list, create, rotate, or delete credentials via `/api/credentials`
- **THEN** write operations (`POST`, `PUT`, `DELETE`) are rejected with `403 Forbidden` and unauthorized read roles are rejected with `403 Forbidden`

#### Scenario: Request targeting another tenant's credential identifier is rejected as not found
- **GIVEN** credential `C2` owned by Tenant B and an authenticated `Owner` caller in Tenant A
- **WHEN** the Tenant A caller requests metadata, rotation, or deletion for `C2`
- **THEN** the API responds with `404 Not Found` and leaves Tenant B's credential untouched
