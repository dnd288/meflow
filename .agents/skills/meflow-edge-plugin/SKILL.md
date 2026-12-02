---
name: meflow-edge-plugin
description: >-
  Build and verify MeFlow.Abstractions plugin contracts, MeFlow.Protocol SignalR
  DTOs, outbound-only meflow-node worker daemon, Capability/Label NodeRouter,
  ChannelReader log/OTel streaming, OfflinePolicies, and plugins under
  src/Plugins/*. Use when working on Edge Nodes or Plugins.
---

# MeFlow Edge Node (`meflow-node`) & Plugin SDK

Authoritative requirements: `FR-3.1..FR-3.3`, `NFR-6` in [docs/prd.md](../../../docs/prd.md) and Section 4 in [docs/architecture.md](../../../docs/architecture.md).

## 1. Strict Plugin SDK Contract (`MeFlow.Abstractions`)

- Plugins under `src/Plugins/*` **MUST ONLY reference `MeFlow.Abstractions`** (never `Core`, `Persistence`, `Mezon`, `Workflows.Elsa`, `Hub`, or `Node`).
- Every plugin exposes:
  - `IMeFlowPlugin` + `PluginManifest` (`Name`, `Version`, `Triggers`, `Actions`, `ConfigSchema`, `RequiredCapabilities`).
  - `ConfigFieldSchema` metadata sufficient for Blazor Portal to auto-generate configuration forms (marking secret fields with `IsSecret = true`).
  - Typed `ITriggerNode` and/or `IActionNode` implementations portable across Cloud Hub (in-process) and `meflow-node` (on-prem/desktop).

## 2. Outbound SignalR Protocol (`/hubs/nodes`)

- `meflow-node` connects **outbound-only** via `wss://<hub-domain>/hubs/nodes` with `Authorization: Bearer <node_token>` (no inbound firewall ports required).
- Hub authenticates `node_token` via `token_hash` lookup and binds `(TenantId, NodeId, AllowedCapabilities)`.
- On connect, Node sends `NodeRegistration` (`nodeId`, `name`, `labels`, `capabilities`, `maxConcurrency`, `pluginVersions`) and maintains periodic heartbeats (`ONLINE` / `OFFLINE` status + `last_heartbeat_at`).
- Node reconnects automatically using exponential backoff with jitter and pulls eligible queued jobs on reconnect.

## 3. Capability Routing, Streaming & Offline Policies

- `NodeRouter` selects an online node matching `TenantId`, `TargetCapability`, and `RequiredLabels` (round-robin or least-busy within `maxConcurrency`).
- Stream `JobLogChunk` and `OtelSpanBatch` back to Hub via `ChannelReader<T>`, propagating `correlation_id` and `node_id`.
- Respect declared `OfflinePolicy` when no matching node is online:
  - `QueueUntilOnline` (with `expires_at` TTL): persist `QUEUED` job in DB and dispatch upon matching node reconnect before TTL expiry.
  - `Fallback`: route to the configured cloud fallback capability (e.g., `mezon.cli.reply` → `mezon.bot.reply`).
  - `FailFast`: fail immediately with actionable status on workflow timeline and DM card `[Retry]`.

## 4. Cross-Platform Rules

- `meflow-node` and plugins must run cleanly on **Linux, macOS, and Windows**:
  - Always use `Path.Combine` / `Path.GetFullPath`; never hardcode `/` or `\` separators or assume case-sensitive filesystems.
  - Handle process exit/kill cleanly for child CLI tools (`git`, `gh`, `agy`, `claude`, `pi`).

## Verification

- Verify `src/Plugins/*/*.csproj` only reference `MeFlow.Abstractions` (and approved third-party NuGet packages).
- Integration test Hub ↔ Node SignalR registration, job dispatch, streaming, disconnect/reconnect recovery, and all three `OfflinePolicy` behaviors.
