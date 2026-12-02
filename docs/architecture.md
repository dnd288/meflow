# MeFlow — System Architecture Blueprint

> **Repository Target:** `https://github.com/dnd288/meflow`
> **Stack:** `.NET 10` · `ASP.NET Core` · `Blazor WASM` · `Mezon.Net.Sdk` (`Mezon.NET`) · `Elsa Workflows 3.10+` (`Elsa.Tenants` + `Elsa Studio`) · `EF Core 10` · `SignalR` · `OpenTelemetry`

---

## 1. High-Level System Topology

MeFlow follows a **Multi-Tenant Cloud Control Plane + Outbound Edge Node** architecture (similar to GitHub Actions Runners / Temporal Workers), purpose-built for the Mezon ecosystem and SME internal system integration:

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="diagrams/system-topology-dark.svg" />
    <img src="diagrams/system-topology-light.svg" alt="MeFlow Hybrid Cloud System Topology" width="100%" />
  </picture>
</p>

> Interactive diagram: [system-topology.html](diagrams/system-topology.html) · Source IR: [system-topology.architecture.json](diagrams/system-topology.architecture.json)

---

## 2. `.NET 10` Solution Blueprint (`MeFlow.slnx`)

The solution enforces strict boundaries between **Contracts**, **Mezon Core**, **Domain Kernel**, **Elsa Adapters**, **Edge Node**, and **Shared Plugins** (any plugin can run in-process on Cloud Hub or on an Edge Node based on configuration):

```text
MeFlow.slnx
├── src/
│   ├── MeFlow.Abstractions/              # Plugin & Node contracts: IMeFlowPlugin, ITriggerNode, IActionNode,
│   │                                     # NodeManifest, ConfigFieldSchema, CapabilityRequirement, OfflinePolicy
│   ├── MeFlow.Protocol/                  # Shared DTOs across Hub <-> Node <-> Blazor WASM (SignalR contracts)
│   ├── MeFlow.Mezon/                     # [CENTER] MezonBotPoolManager (Shared + BYO Bots via Mezon.Net.Sdk),
│   │                                     # InteractiveCardBuilder (3.2KB UTF-16 chunker), InteractionSecurity,
│   │                                     # ShadowMessageFilter, MezonDesktopMcpClient
│   ├── MeFlow.Core/                      # ApprovalHub (atomic transitions), NodeRouter, CredentialVault,
│   │                                     # OutboxDispatcher, IdempotencyService, TenantQuotas
│   ├── MeFlow.Persistence/               # EF Core 10 DbContext, Global Tenant Query Filters,
│   │                                     # Providers: Npgsql (PostgreSQL), SqlServer (Azure SQL), Sqlite (WAL)
│   ├── MeFlow.Workflows.Elsa/            # Thin Elsa 3.10+ Integration: Tenants resolver, Bookmarks,
│   │                                     # Activities (SendMezonCard, RunNodeAction, CallWebhook...), Triggers
│   ├── MeFlow.Hub/                       # [EXE 1 - Cloud Control Plane] ASP.NET Core Host, SignalR Gateways,
│   │                                     # Elsa Studio host, Blazor WASM static hosting, OTel OTLP
│   ├── MeFlow.Node/                      # [EXE 2 - Edge Connector] Lightweight worker daemon (Windows/Linux/macOS),
│   │                                     # Auto-reconnect SignalR client, capability heartbeats, local plugin loader
│   ├── MeFlow.Web.Client/                # [FE] Blazor WASM Portal (Graphite Design System) + Elsa Studio integration
│   └── Plugins/                          # Independent Class Libraries (reference ONLY MeFlow.Abstractions)
│       ├── MeFlow.Plugin.MezonCli/       # Desktop MCP (:3179) + mezon-cli actions
│       ├── MeFlow.Plugin.CodingAgent/    # agy / claude / pi runner + git worktree + stream codecs
│       ├── MeFlow.Plugin.GitHubPr/       # GitHub/Azure DevOps PR metadata guard & parser
│       ├── MeFlow.Plugin.MailClient/     # IMAP/SMTP, Gmail & Microsoft 365 Mail Client
│       ├── MeFlow.Plugin.Slack/          # Slack Web API poller & thread reply
│       ├── MeFlow.Plugin.HttpWebhook/    # Generic HTTP / OpenAPI / Webhook connector
│       └── MeFlow.Plugin.SqlDatabase/    # Safe parameterized SQL query node (runs on Office Edge Node)
└── tests/
    ├── MeFlow.UnitTests/                 # Approval state machine, chunking, tenant isolation, codecs
    └── MeFlow.IntegrationTests/          # Testcontainers (Postgres + Redis) + SignalR Hub<->Node + Elsa Bookmark tests
```

---

## 3. Multi-Tenancy & Security Design

### 3.1. Tenant Isolation Layers
1. **Identity & Tenant Resolution (`ITenantContext`)**:
   - Web Portal: JWT / Cookie claims issued from Mezon OAuth2 containing `tenant_id` and `role`.
   - Edge Node: `NodeToken` hash mapped to `(TenantId, NodeId, AllowedCapabilities)`.
   - Mezon Incoming Event: `MezonBotPoolManager` resolves `TenantId` via `BotId` (BYO Bot) or the `TenantClanBindings (ClanId -> TenantId)` table (Official Shared Bot).
   - **Elsa 3 (`Elsa.Tenants`)**: Custom `ITenantResolver` reads `ITenantContext` to completely isolate Workflow Definitions, Instances, and Bookmarks via `UseEntityFrameworkCoreStore()`.
2. **Database Enforcement**:
   - Every business entity implements `ITenantScoped { Guid TenantId { get; } }`.
   - `MeFlowDbContext` enforces an **EF Core Global Query Filter** (`e => e.TenantId == _tenantContext.TenantId`) and automatically stamps `TenantId` inside `SaveChangesAsync`.
3. **Secrets Vault**:
   - Credentials (BYO Bot tokens, Slack tokens, IMAP/DB passwords) are stored in the `credentials` table as ciphertext using **ASP.NET Core Data Protection** (with per-tenant encryption keys or Azure Key Vault KMS).

### 3.2. Mezon Interactive Security (`InteractionActorTrust`)
Per the `Mezon.Net.Sdk` specification, `MessageButtonClicked` can return `ActorTrust = ClientSupplied`. MeFlow therefore enforces **3 verification layers** before resuming any Elsa Bookmark:
1. Button `CustomId` embeds a ULID `approval_id` paired with an **HMAC-SHA256 signature** (`apv:<ulid>:<sig>`).
2. Hub loads the `ApprovalRecord` from the database and validates `record.TenantId`, `record.AllowedActorUserIds` (Mezon owners/approvers), and `record.Status == Pending`.
3. Executes an **optimistic concurrency lock** (`UPDATE approvals SET status = 'PROCESSING', version = version + 1 WHERE id = @id AND status = 'PENDING'`) before triggering any side effect.

### 3.3. Workflow Execution Sandbox
- **C# Evaluator is completely disabled** in Elsa configuration on Cloud Hub.
- Tenants may only use **Liquid templates**, a bounded **Jint JavaScript sandbox** (capped at 128 MB RAM / 2 s CPU / max statements), and vetted **typed Activities**.

---

## 4. Hub ↔ Edge Node Protocol & Capability Routing

### 4.1. Outbound SignalR Handshake
- `meflow-node` connects outbound to `wss://<hub-domain>/hubs/nodes` using `Authorization: Bearer <node_token>` (traversing standard HTTPS/443 behind Cloudflare/Nginx/Caddy).
- On connect, the Node sends `NodeRegistration`:
  ```json
  {
    "nodeId": "node_01J...",
    "name": "desktop-duong",
    "labels": ["desktop", "linux", "repo:pathway"],
    "capabilities": ["mezon.cli.reply", "agent.run", "github_pr.review"],
    "maxConcurrency": 2,
    "pluginVersions": { "CodingAgent": "1.0.0", "MezonCli": "1.0.0" }
  }
  ```

### 4.2. Execution Flow & Streaming
1. The `RunNodeAction` Elsa Activity creates a `Job` record (with `IdempotencyKey`, `TargetCapability`, and `RequiredLabels`) in the database and invokes `NodeRouter`.
2. `NodeRouter` selects the best matching online Node (round-robin / least-busy).
3. Hub dispatches `DispatchJobCommand` over SignalR to the Node; the Node executes locally and streams `JobLogChunk` / `OtelSpanBatch` back to Hub via `ChannelReader<T>`.
4. Upon completion, the Node calls `CompleteJob(jobId, output)` → Hub persists the result and calls `IWorkflowResumer.ResumeBookmarkAsync(...)` so Elsa continues to the next step.

### 4.3. Offline Policies
Each Action Node declares its behavior when no matching Node is online:
- **`QueueUntilOnline` (with TTL)**: The Job remains `QUEUED` in the database; as soon as a matching `meflow-node` reconnects, Hub dispatches unexpired jobs.
- **`Fallback`**: Routes execution to a Cloud fallback capability (e.g., `mezon.cli.reply` falls back to `mezon.bot.reply`).
- **`FailFast`**: Fails immediately to the workflow timeline / DM card with a `[Retry]` action button.

---

## 5. Database Schema (EF Core 10 — Multi-Provider)

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="diagrams/database-schema-dark.svg" />
    <img src="diagrams/database-schema-light.svg" alt="MeFlow Multi-Provider Database Schema ERD" width="100%" />
  </picture>
</p>

> Interactive diagram: [database-schema.html](diagrams/database-schema.html) · Source IR: [database-schema.erd.json](diagrams/database-schema.erd.json)

- **Provider Switching**:
  - **PostgreSQL (`Npgsql`)**: Default SaaS production backend (`JSONB`, `FOR UPDATE SKIP LOCKED`, composite indexes on `(tenant_id, status)`).
  - **Azure SQL / SQL Server**: Supported for enterprises running on Microsoft infrastructure.
  - **SQLite (WAL mode)**: Single-container self-host mode and fast local integration testing.

---

## 6. Deployment & Scaling Progression

| Stage | Recommended Infrastructure | Operational Details |
|---|---|---|
| **Stage 1: Single VPS (Dogfood & Closed Beta)** | 1 Linux VPS (2 vCPU / 4 GB RAM) + Docker Compose | `MeFlow.Hub` (hosting Blazor WASM + Elsa Studio) + `PostgreSQL` + `Redis` + Caddy/Nginx TLS `:443` |
| **Stage 2: Multi-Replica Cloud SaaS** | ≥ 2 `MeFlow.Hub` containers behind a Load Balancer | Enable **Redis SignalR Backplane**, **Redis Distributed Locks** (Idempotency), **`Mezon.Net.Sdk.Caching.Redis`**, and **Elsa Distributed Locking (Redis)** |
| **Stage 3: High-Throughput Enterprise** | Dedicated Worker Pool + Message Broker | Enable **MassTransit + RabbitMQ / Azure Service Bus** for Outbox transport & tenant-isolated queues; optional dedicated DB schema per Enterprise tenant |
| **Self-Hosted Enterprise Package** | `docker compose up -d` | `meflow-hub` container running in `SingleTenant` mode with local PostgreSQL/SQLite and License Key |
