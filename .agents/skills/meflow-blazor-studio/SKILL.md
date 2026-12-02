---
name: meflow-blazor-studio
description: >-
  Develop MeFlow.Web.Client Blazor WebAssembly Portal with Graphite Design System
  styling, embedded Elsa Studio (/studio), real-time /hubs/portal Approval Inbox
  sync, and dynamic forms generated from Plugin ConfigFieldSchema. Use when
  working on MeFlow.Web.Client or Portal endpoints in MeFlow.Hub.
---

# MeFlow Blazor WASM Portal & Elsa Studio

Authoritative requirements: `FR-2.1`, `FR-3.3`, `FR-4.2` in [docs/prd.md](../../../docs/prd.md) and Section 1–2 in [docs/architecture.md](../../../docs/architecture.md).

## 1. Portal & Elsa Studio Hosting

- `MeFlow.Web.Client` is hosted by `MeFlow.Hub` as a Blazor WebAssembly application.
- Embed **Elsa Studio** under `/studio` with tenant context propagated via the authenticated Mezon OAuth2 session/claims (no cross-tenant workflow definition or instance visibility).
- Follow the **Graphite Design System** visual language consistently across Portal views (Workspace switcher, Bot Setup, Node Fleet status, Credentials Vault, Approval Inbox, Execution Timeline).

## 2. Real-Time Approval Inbox (`/hubs/portal`)

- Connect to `/hubs/portal` via SignalR for live updates when approvals arrive or change state.
- Support inline editable `Textarea` drafts and `Approve`, `Reject`, `Rework`, and `Dismiss/Archive` actions matching Mezon DM cards.
- Disable action buttons optimistically while a request is in-flight and reconcile immediately with SignalR state broadcasts so Web Portal and Mezon DM never drift.

## 3. Dynamic Plugin & Template Config Forms

- Render configuration forms dynamically from `PluginManifest.ConfigSchema` (`ConfigFieldSchema`) and SME Template wizard variables.
- **Secret Field Hygiene**:
  - Render `IsSecret = true` inputs as masked password fields.
  - Display "Configured (••••)" indicators for saved credentials—**never** expect or render decrypted secret values from Hub APIs.

## Verification

- Build `MeFlow.Web.Client` and `MeFlow.Hub` (`dotnet build`) without WASM trimming/AOT warnings breaking reflection-based DTOs.
- Verify Portal SignalR updates and dynamic schema form rendering (including masked secrets) via bUnit/Playwright or integration checks.
