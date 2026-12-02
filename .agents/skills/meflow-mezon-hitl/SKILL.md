---
name: meflow-mezon-hitl
description: >-
  Implement and verify Mezon.Net.Sdk integration, MezonBotPoolManager (Shared,
  BYO, and Shadow/MCP modes), 3.2KB UTF-16 safe InteractiveCardBuilder chunking,
  3-layer InteractionActorTrust.ClientSupplied security guards, and two-way DM
  to Web Inbox approval sync. Use when editing MeFlow.Mezon or HITL ApprovalHub.
---

# MeFlow Mezon Integration & HITL Security

Authoritative requirements: `FR-1.1..FR-1.3`, `FR-4.1..FR-4.3`, `NFR-3`, `NFR-4` in [docs/prd.md](../../../docs/prd.md) and Section 3.2 in [docs/architecture.md](../../../docs/architecture.md).

## 1. Multi-Tenant Bot Pool (`MezonBotPoolManager`)

Support all three Mezon identity modes without cross-tenant mixing:
1. **Official Shared Bot (`SHARED`)**: Map incoming `ClanId` → `TenantId` via `TenantClanBindings`. Reject unbound clans cleanly.
2. **Bring Your Own Enterprise Bot (`BYO`)**: Decrypt `BotToken` from `CredentialVault` per `TenantId`, manage bot client lifecycle (start/stop/health/reconnect), and map incoming events directly via `BotId` → `TenantId`.
3. **Shadow & Personal Identity Bridge (`SHADOW`)**: Route authorized personal-identity actions via `meflow-node` + `MezonDesktopMcpClient` (`:3179`) using `ShadowMessageFilter` so bot echoes or unauthorized loops are prevented.

## 2. Interactive Card Builder & 3.2 KB UTF-16 Safe Chunking

Mezon transport enforces a strict payload limit (~3.2 KB). `InteractiveCardBuilder` MUST:
- Measure UTF-16 / transport size accurately before sending.
- Split oversized card bodies across sequential chunks **without** splitting UTF-16 surrogate pairs (emojis/CJK) or breaking Markdown code fences / links.
- Preserve interactive elements (Title, Status Badges, Fields, Inline Editable `Textarea`, Action Buttons) on the actionable card message so users can approve/edit directly in DM.

## 3. Mandatory 3-Layer `ClientSupplied` Interaction Guard (`NFR-3`)

In `Mezon.Net.Sdk`, `MessageButtonClicked` can report `ActorTrust = ClientSupplied`. Never authorize an action from the incoming event alone. Enforce all 3 layers in order:

1. **Cryptographic CustomId Validation**:
   - Format button `CustomId` as `apv:<ulid>:<hmac-sha256>` (plus action verb).
   - Verify the HMAC signature in constant time before querying business state. Reject tampered/malformed IDs immediately.
2. **Authoritative DB & Tenant Authorization**:
   - Load `ApprovalRecord` by `<ulid>` within the resolved `TenantId`.
   - Verify `record.TenantId` matches the bot/channel tenant, `actorUserId` is in `record.AllowedActorUserIds`, and `record.Status == ApprovalStatus.Pending`.
3. **Atomic Optimistic Concurrency Lock**:
   - Execute an atomic compare-and-set transition (`PENDING -> PROCESSING` incrementing `row_version`) before dispatching side effects or resuming Elsa Bookmarks.
   - If 0 rows are affected (double-click, race between Mezon DM and Web Portal, or replay), return an idempotent "already processed" response and trigger **zero** side effects.

## 4. Two-Way Real-Time Sync (`FR-4.2`)

- Actions (`Approve`, `Reject`, `Rework`, `Edit Draft`, `Archive/Dismiss`) from either Mezon DM or Blazor Portal Inbox execute through the same `ApprovalHub` service.
- Update the DM card in-place to reflect the final state (`PROCESSING` → `APPROVED` / `REJECTED`) and broadcast the state change to `/hubs/portal` via SignalR.

## Verification

- Unit test UTF-16 boundary chunking with multi-byte emojis, Markdown code fences, and >3.2 KB payloads.
- Unit & integration test all 3 security layers: invalid HMAC rejected, wrong tenant rejected, unauthorized actor rejected, and concurrent double-click triggers exactly-once side effect.
