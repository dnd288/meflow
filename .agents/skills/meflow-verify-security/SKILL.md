---
name: meflow-verify-security
description: >-
  Run MeFlow's pre-PR and pre-archive verification gate covering dotnet build,
  unit and Testcontainers integration tests, openspec validate --all, and a
  systematic audit of all 6 Non-Functional Requirements (NFR-1..NFR-6). Use
  before opening/merging Implementation PRs or running openspec archive.
---

# MeFlow Verification & Security Gate

Use this runbook as the mandatory quality and security gate before marking an implementation PR ready or archiving an OpenSpec change.

## 1. Automated Build, Test & OpenSpec Checks

Run all checks in `/home/mrdnd/src/meflow`:

```bash
# 1. OpenSpec validation (all active changes & specs)
npx --yes @fission-ai/openspec@latest validate --all

# 2. Solution build (when MeFlow.slnx exists)
dotnet build --configuration Release

# 3. Unit + Integration tests (Docker required for Testcontainers Postgres/Redis)
dotnet test --configuration Release --no-build
```

Also verify `openspec/changes/<change-id>/tasks.md` has every pre-archive checkbox marked `[x]` accurately.

## 2. Dependency & Diagram Hygiene Checks

Confirm no plugin under `src/Plugins/*` references internal server/domain assemblies:
```bash
grep -rn "ProjectReference" src/Plugins/ 2>/dev/null | grep -v "MeFlow.Abstractions" || true
```
Any match outside `MeFlow.Abstractions` is a **blocker**.

Confirm zero raw Mermaid code blocks exist in project documentation (`README.md`, `docs/`, `openspec/`):
```bash
grep -rn '```mermaid' README.md docs/ openspec/ 2>/dev/null || true
```
Any Mermaid block must be replaced with an Archify diagram (`docs/diagrams/`).

## 3. NFR Security Audit Checklist

Verify every item relevant to the change:

- [ ] **NFR-1 (Tenant Isolation)**: Every new DB entity implements `ITenantScoped`; `MeFlowDbContext` global query filter applies; `Elsa.Tenants` resolver isolates workflows; cross-tenant read/write rejection test exists and passes.
- [ ] **NFR-2 (Zero-Trust Sandbox)**: C# Evaluator remains disabled on Cloud Hub; Jint JS engine enforces memory/timeout/statement caps; no shell/CLI/DB execution runs on Cloud Hub.
- [ ] **NFR-3 (`ClientSupplied` Guard)**: Interactive Mezon buttons validate `apv:<ulid>:<hmac>`, verify DB `TenantId` + `AllowedActorUserIds` + `Pending` status, and acquire an atomic `PENDING -> PROCESSING` lock; double-click test passes.
- [ ] **NFR-4 (Reliability & Idempotency)**: External side effects use Transactional Outbox and `IdempotencyKey` guards.
- [ ] **NFR-5 (Observability)**: Traces/logs include `tenant_id`, `workflow_instance_id`, `correlation_id`, and `node_id` (for Edge jobs).
- [ ] **Secrets Hygiene (`FR-5.2`)**: Secrets encrypted via Data Protection / KMS; zero plaintext tokens/passwords in API DTOs, exception messages, or logs.
- [ ] **Cross-Platform (`NFR-6`)**: `meflow-node` and plugin file operations avoid hardcoded `/` or `\` separators.

## Output Format

Report:
1. Exact commands executed and pass/fail counts (no extrapolated numbers).
2. Dependency hygiene check result.
3. NFR audit verdict (`PASS` / `FAIL` with file + line evidence for any findings).
