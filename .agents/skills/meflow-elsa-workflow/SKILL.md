---
name: meflow-elsa-workflow
description: >-
  Configure and extend Elsa Workflows 3.10+ with Elsa.Tenants isolation,
  persistent HITL Bookmarks, thin Activity/Trigger adapters, Liquid and bounded
  Jint JavaScript sandboxing (with C# Evaluator disabled), and SME Template Store
  wizards. Use when editing MeFlow.Workflows.Elsa or workflow definitions.
---

# MeFlow Elsa Workflows 3.10+ & Zero-Trust Sandbox

Authoritative requirements: `FR-2.1`, `FR-2.2`, `FR-4.3`, `NFR-1`, `NFR-2` in [docs/prd.md](../../../docs/prd.md).

## 1. Multi-Tenancy (`Elsa.Tenants`)

- Wire a custom `ITenantResolver` in `MeFlow.Workflows.Elsa` that reads `ITenantContext` (populated by OAuth2/API, `MezonBotPoolManager`, or SignalR Hub).
- Back Elsa Workflow Definitions, Instances, Bookmarks, and Execution Logs with `UseEntityFrameworkCoreStore()` using the same multi-provider strategy (`PostgreSQL`, `Azure SQL`, `SQLite`), isolated by `TenantId`.
- Ensure background timers/Cron triggers and bookmark resumptions re-hydrate `ITenantContext` for the owning tenant before invoking any `MeFlow.Core` or `MeFlow.Mezon` service.

## 2. Zero-Trust Expression Sandbox (`NFR-2`)

- **Disable C# Evaluator completely** on Cloud Hub (`Elsa` configuration must not register or expose C# script evaluation for tenant workflows).
- Enable only:
  - **Liquid templates** for safe text/payload formatting.
  - **Jint JavaScript engine** with strict resource caps (128 MB memory limit, 2-second execution timeout, max statements/recursion cap).
  - **Typed Activities** explicitly registered by MeFlow (`SendMezonCard`, `RunNodeAction`, `CallWebhook`, `WaitForApproval`, etc.).

## 3. Thin Adapters & Durable HITL Bookmarks

- Keep Elsa Activities and Triggers **thin**: validate inputs, read/write workflow variables, and delegate stateful work (`ApprovalHub`, `NodeRouter`, `OutboxDispatcher`) to `MeFlow.Core`.
- For Human-in-the-Loop pauses (`WaitForApproval` / `RunNodeAction`):
  - Persist deterministic Elsa Bookmarks bound to `ApprovalRecord.Id` or `Job.Id`.
  - Resume via `IWorkflowResumer.ResumeBookmarkAsync(...)` only after `MeFlow.Core` acquires the atomic `PENDING -> PROCESSING` lock or records `CompleteJob`.
  - Bookmarks MUST survive Hub restarts and span multi-hour/multi-day waits.

## 4. SME Template Store (`FR-2.2`)

- Define parameterized workflow templates (e.g., HR Leave, Expense Approval, CRM Lead Alert, PR Review Copilot, Email AI Triage, IT Helpdesk) with:
  - Typed wizard configuration inputs (channel IDs, approvers, node labels, thresholds).
  - Versioned publish/unpublish lifecycle via Elsa Workflow Studio.

## Verification

- Verify via startup/configuration tests that C# expression evaluation is disabled and throws/rejects if attempted.
- Verify Jint sandbox aborts runaway loops or excessive allocations within limits.
- Integration test creating a bookmark, restarting/rebuilding the scope, and resuming exactly once via `ApprovalHub` / `CompleteJob`.
