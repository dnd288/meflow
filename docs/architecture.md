# MeFlow — System Architecture Blueprint

> **Repository Target:** `https://github.com/dnd288/meflow`
> **Stack:** `.NET 10` · `ASP.NET Core` · `Blazor WASM` · `Mezon.Net.Sdk` (`Mezon.NET`) · `Elsa Workflows 3.10+` (`Elsa.Tenants` + `Elsa Studio`) · `EF Core 10` · `SignalR` · `OpenTelemetry`

---

## 1. High-Level System Topology

MeFlow được thiết kế theo mô hình **Multi-Tenant Cloud Control Plane + Outbound Edge Node** (tương tự GitHub Actions Runner / Temporal Worker), tối ưu cho hệ sinh thái Mezon và bài toán kết nối hạ tầng nội bộ của SME:

```mermaid
flowchart TB
    subgraph Clients["Client Surface"]
        MZ["Mezon App (Users / Admins)\nCommands, Mentions, DM Interactive Cards"]
        BW["Browser / Mobile (Blazor WASM Hosted)\n• MeFlow Portal (Graphite UI)\n• Elsa Studio (/studio)"]
    end

    subgraph Cloud["MeFlow Cloud Control Plane (.NET 10 — Multi-Replica Ready)"]
        API["ASP.NET Core API & OAuth2\n(/api/v1/*, Tenants, Vault, Quotas)"]
        MEZON["Mezon Platform Core (Mezon.Net.Sdk)\n• Official Shared Bot\n• BYO Tenant Bot Pool\n• Card Chunking & HMAC Button Guard"]
        ELSA["Elsa Workflows 3.10+ (Elsa.Tenants)\n• Liquid / Jint Sandbox\n• Persistent HITL Bookmarks\n• Thin Activity/Trigger Adapters"]
        CORE["Domain Services\n• ApprovalHub & State Machine\n• Capability NodeRouter\n• Transactional Outbox & Idempotency"]
        GW["SignalR Real-Time Gateway\n• /hubs/nodes (Edge Nodes)\n• /hubs/portal (Blazor Live UI)"]
        OTEL["OpenTelemetry Exporter\n(OTLP -> Blazo / Tempo)"]

        API <--> CORE
        MEZON <--> CORE
        ELSA <--> CORE
        CORE <--> GW
        CORE --> OTEL
    end

    subgraph Data["Persistence & Scale Backbone"]
        DB[("Primary Database (EF Core 10)\nPostgreSQL (SaaS) / Azure SQL / SQLite\n+ Elsa Persistence")]
        REDIS[("Redis\n• SignalR Backplane\n• Mezon.NET L2 Cache\n• Distributed Idempotency Locks")]
        MQ[("Optional Async Broker (GA Scale)\nRabbitMQ / Azure Service Bus via MassTransit")]
    end

    subgraph Edge["SME On-Prem / Desktop Edge Nodes (Outbound HTTPS:443)"]
        N1["meflow-node (Office Server)\n• ERP / MISA / Odoo / SQL Internal\n• Custom Company Plugins"]
        N2["meflow-node (Dev Workstation)\n• Mezon Desktop MCP (:3179)\n• Coding Agent (agy/claude/pi) + git/gh"]
        N3["meflow-node (Mail / Bridge Host)\n• Omamail (.NET in-process)\n• IMAP / SMTP Internal"]
    end

    MZ <-->|"Mezon TCP/WSS"| MEZON
    BW <-->|"HTTPS REST + SignalR"| API
    BW <-->|"SignalR"| GW
    CORE <--> DB
    ELSA <--> DB
    GW <--> REDIS
    MEZON <--> REDIS
    CORE -.->|"Scale-out Option"| MQ
    N1 <-->|"Outbound SignalR WSS (No Inbound Port)"| GW
    N2 <-->|"Outbound SignalR WSS"| GW
    N3 <-->|"Outbound SignalR WSS"| GW
```

---

## 2. `.NET 10` Solution Blueprint (`MeFlow.slnx`)

Cấu trúc solution chia rạch ròi giữa **Contracts**, **Mezon Core**, **Domain Kernel**, **Elsa Adapter**, **Edge Node** và **Plugins dùng chung** (một plugin có thể chạy in-process trên Cloud Hub hoặc trên Edge Node tùy cấu hình):

```text
MeFlow.slnx
├── src/
│   ├── MeFlow.Abstractions/              # Plugin & Node contracts: IMeFlowPlugin, ITriggerNode, IActionNode,
│   │                                     # NodeManifest, ConfigFieldSchema, CapabilityRequirement, OfflinePolicy
│   ├── MeFlow.Protocol/                  # Shared DTOs giữa Hub <-> Node <-> Blazor WASM (SignalR contracts)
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
│   └── Plugins/                          # Independent Class Libraries (chỉ reference MeFlow.Abstractions)
│       ├── MeFlow.Plugin.MezonCli/       # Desktop MCP (:3179) + mezon-cli actions
│       ├── MeFlow.Plugin.CodingAgent/    # agy / claude / pi runner + git worktree + stream codecs
│       ├── MeFlow.Plugin.GitHubPr/       # GitHub/Azure DevOps PR metadata guard & parser
│       ├── MeFlow.Plugin.Omamail/        # Direct in-process omamail-classifier + IMAP/SMTP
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
   - Web Portal: JWT / Cookie claims từ Mezon OAuth2 chứa `tenant_id` và `role`.
   - Edge Node: `NodeToken` hash map tới `(TenantId, NodeId, AllowedCapabilities)`.
   - Mezon Incoming Event: `MezonBotPoolManager` gắn `TenantId` dựa trên `BotId` (BYO Bot) hoặc bảng `TenantClanBindings (ClanId -> TenantId)` (Official Shared Bot).
   - **Elsa 3 (`Elsa.Tenants`)**: Custom `ITenantResolver` đọc `ITenantContext` để cô lập hoàn toàn Workflow Definitions, Instances và Bookmarks bằng `UseEntityFrameworkCoreStore()`.
2. **Database Enforcement**:
   - Tất cả entity đều implement `ITenantScoped { Guid TenantId { get; } }`.
   - `MeFlowDbContext` áp dụng **EF Core Global Query Filter** (`e => e.TenantId == _tenantContext.TenantId`) và tự động gán `TenantId` trong `SaveChangesAsync`.
3. **Secrets Vault**:
   - Credentials (BYO Bot tokens, Slack tokens, IMAP/DB passwords) lưu ở bảng `credentials` dưới dạng ciphertext sử dụng **ASP.NET Core Data Protection** (kèm key encryption per-tenant hoặc Azure Key Vault KMS).

### 3.2. Mezon Interactive Security (`InteractionActorTrust`)
Theo đặc tả của `Mezon.Net.Sdk`, `MessageButtonClicked` trả về `ActorTrust = ClientSupplied`. Do đó MeFlow áp dụng **3 lớp kiểm tra** trước khi resume Elsa Bookmark:
1. Button `CustomId` chứa `approval_id` dạng ULID kèm **HMAC-SHA256 signature** (`apv:<ulid>:<sig>`).
2. Hub tra cứu `ApprovalRecord` trong DB, kiểm tra `record.TenantId`, `record.AllowedActorUserIds` (bao gồm Mezon owner/approvers), và `record.Status == Pending`.
3. Thực hiện **optimistic concurrency lock** (`UPDATE approvals SET status = 'PROCESSING', version = version + 1 WHERE id = @id AND status = 'PENDING'`) trước khi kích hoạt side-effect.

### 3.3. Workflow Execution Sandbox
- **C# Evaluator bị tắt hoàn toàn** trong cấu hình Elsa trên Cloud Hub.
- Tenant chỉ được dùng **Liquid templates**, **Jint JavaScript sandbox** (giới hạn 128MB RAM / 2s CPU / max statements), và các **typed Activities** đã kiểm duyệt.

---

## 4. Hub ↔ Edge Node Protocol & Capability Routing

### 4.1. Outbound SignalR Handshake
- `meflow-node` kết nối outbound tới `wss://<hub-domain>/hubs/nodes` bằng `Authorization: Bearer <node_token>` (đi qua HTTPS/443 chuẩn qua Cloudflare/Nginx/Caddy).
- Khi kết nối, Node gửi `NodeRegistration`:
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
1. Elsa Activity `RunNodeAction` tạo bản ghi `Job` (kèm `IdempotencyKey` và `TargetCapability` / `RequiredLabels`) trong DB và gọi `NodeRouter`.
2. `NodeRouter` chọn Node online phù hợp nhất (round-robin / least-busy).
3. Hub gửi `DispatchJobCommand` qua SignalR tới Node; Node thực thi cục bộ và stream `JobLogChunk` / `OtelSpanBatch` ngược về Hub qua `ChannelReader<T>`.
4. Khi hoàn thành, Node gọi `CompleteJob(jobId, output)` → Hub ghi DB và gọi `IWorkflowResumer.ResumeBookmarkAsync(...)` để Elsa chạy tiếp node kế tiếp.

### 4.3. Offline Policies
Mỗi Action Node khai báo chính sách khi không có Node phù hợp đang online:
- **`QueueUntilOnline` (with TTL)**: Job giữ trạng thái `QUEUED` trong DB; ngay khi `meflow-node` reconnect, Hub đẩy các job còn hạn xuống thực thi.
- **`Fallback`**: Chuyển sang capability dự phòng trên Cloud (ví dụ: `mezon.cli.reply` fallback sang `mezon.bot.reply`).
- **`FailFast`**: Trả lỗi tức thì về workflow / DM card kèm nút `[Retry]`.

---

## 5. Database Schema (EF Core 10 — Multi-Provider)

```mermaid
erDiagram
    TENANTS ||--o{ TENANT_USERS : has
    TENANTS ||--o{ MEZON_BOTS : owns
    TENANTS ||--o{ NODES : registers
    TENANTS ||--o{ CREDENTIALS : stores
    TENANTS ||--o{ APPROVALS : tracks
    TENANTS ||--o{ JOBS : executes
    TENANTS ||--o{ CHECKPOINTS : saves
    TENANTS ||--o{ AUDIT_LOGS : records
    APPROVALS ||--o| JOBS : triggers

    TENANTS {
        uuid id PK
        string slug UK
        string name
        string plan_tier
        jsonb quota_limits
        timestamp created_at
    }
    MEZON_BOTS {
        uuid id PK
        uuid tenant_id FK
        bigint bot_id
        string mode "SHARED | BYO | SHADOW"
        string clan_id
        bytea encrypted_token
        string status
    }
    NODES {
        uuid id PK
        uuid tenant_id FK
        string name
        string token_hash UK
        jsonb labels
        jsonb capabilities
        string status "ONLINE | OFFLINE"
        timestamp last_heartbeat_at
    }
    APPROVALS {
        uuid id PK
        uuid tenant_id FK
        string workflow_instance_id
        string bookmark_id
        string status "PENDING | PROCESSING | APPROVED | REJECTED | DISMISSED"
        jsonb card_spec
        text draft_text
        string dm_channel_id
        string dm_message_id
        int row_version
    }
    JOBS {
        uuid id PK
        uuid tenant_id FK
        string idempotency_key
        string capability
        uuid assigned_node_id
        string offline_policy
        string status "QUEUED | RUNNING | SUCCEEDED | FAILED"
        jsonb payload
        jsonb result
        timestamp expires_at
    }
```

- **Provider Switching**:
  - **PostgreSQL (`Npgsql`)**: Production SaaS mặc định (`JSONB`, `FOR UPDATE SKIP LOCKED`, index theo `(tenant_id, status)`).
  - **Azure SQL / SQL Server**: Hỗ trợ doanh nghiệp dùng hạ tầng Microsoft.
  - **SQLite (WAL mode)**: Mode self-host 1-container hoặc local integration testing.

---

## 6. Deployment & Scaling Progression

| Giai đoạn | Hạ tầng đề xuất | Chi tiết vận hành |
|-----------|------------------|-------------------|
| **Stage 1: Single VPS (Dogfood & Closed Beta)** | 1 VPS Linux (2 vCPU / 4GB RAM) + Docker Compose | `MeFlow.Hub` (bao gồm Blazor WASM + Elsa Studio) + `PostgreSQL` + `Redis` + Caddy/Nginx TLS `:443` |
| **Stage 2: Multi-Replica Cloud SaaS** | ≥ 2 `MeFlow.Hub` containers sau Load Balancer | Bật **Redis SignalR Backplane**, **Redis Distributed Lock** (Idempotency), **`Mezon.Net.Sdk.Caching.Redis`**, **Elsa Distributed Locking (Redis)** |
| **Stage 3: High-Throughput Enterprise** | Tách Worker Pool + Message Broker | Bật **MassTransit + RabbitMQ / Azure Service Bus** làm transport cho Outbox & Tenant-isolated queues; tùy chọn dedicated DB schema per Enterprise tenant |
| **Self-Hosted Enterprise Package** | `docker compose up -d` | Image `meflow-hub` chạy chế độ `SingleTenant` với PostgreSQL/SQLite cục bộ và License Key |
