# MeFlow — Product Requirements Document (PRD)

> **Product:** MeFlow (`https://github.com/dnd288/meflow`)
> **Category:** Multi-Tenant Mezon Bot & Workflow Automation SaaS for SMEs
> **Platform Stack:** `.NET 10` · `Mezon.NET` (`Mezon.Net.Sdk`) · `Elsa Workflows 3.10+` (`Elsa.Tenants`) · `Blazor WASM` · `PostgreSQL / Azure SQL / SQLite` · `SignalR`
> **Companion Project:** `mezon-assistant` (Open-source Go Personal Assistant Edition)

---

## 1. Executive Summary & Vision

**MeFlow** là nền tảng SaaS giúp các doanh nghiệp nhỏ và vừa (**SME**) sử dụng **Mezon** làm trung tâm điều hành công việc hàng ngày có thể **tạo bot, thiết kế quy trình tự động hóa (Workflows), và kết nối phần mềm nội bộ chỉ trong vài phút**.

Khác với các nền tảng automation tổng quát (Zapier, n8n, Make) thường đòi hỏi doanh nghiệp phải mở port firewall, tự cấu hình bot protocol phức tạp và đẩy dữ liệu nhạy cảm lên cloud, **MeFlow** giải quyết bằng kiến trúc **Mezon-First Hybrid Cloud**:

1. **Cloud Control Plane (24/7)**: Quản lý tập trung Bot Mezon (Official SaaS Bot hoặc BYO Bot), Elsa Workflow Studio, Human-in-the-Loop Approval Center, Credentials Vault và Multi-Tenant Workspace.
2. **On-Prem / Desktop Edge Connector (`meflow-node`)**: Agent nhẹ kết nối đi ra (outbound HTTPS/SignalR `:443`, không cần mở port) cài tại server công ty hoặc máy cá nhân để tích hợp trực tiếp vào ERP, CRM, Kế toán (MISA, Odoo), Database nội bộ, Git repos, Coding Agent (`agy`/`claude`/`pi`) hoặc Mezon Desktop MCP mà **dữ liệu nhạy cảm và source code không cần rời khỏi hạ tầng nội bộ**.

---

## 2. Target Personas & Use Cases

| Persona | Mục tiêu chính | Nỗi đau hiện tại | Giá trị từ MeFlow |
|---------|----------------|------------------|-------------------|
| **SME Owner / Ops Manager** | Tự động hóa duyệt đơn (nghỉ phép, chi phí, mua hàng), báo cáo doanh thu/lead ngay trên Mezon | Phải chuyển qua lại nhiều app, duyệt thủ công trong chat dễ trôi tin nhắn, thiếu lịch sử audit | Bật template có sẵn trong 2 phút; bấm `[Approve]` / `[Reject]` ngay trên DM Mezon |
| **Internal IT / Tech Lead** | Kết nối Mezon với GitHub/Azure DevOps, Jira, hệ thống cảnh báo server, DB nội bộ | Tự code từng con bot riêng tốn thời gian, khó bảo trì token, ngại mở firewall cho cloud webhook | Dùng `meflow-node` outbound nối vào mạng nội bộ; phát triển thêm node riêng bằng `MeFlow.Plugin.Sdk` |
| **Mezon End User (Nhân viên)** | Gửi yêu cầu, tra cứu dữ liệu, nhận thông báo công việc qua bot quen thuộc | Không biết lệnh phức tạp, giao diện rời rạc | Dùng slash/prefix commands, form tương tác, dropdown và nút bấm ngay trong Mezon |
| **Plugin / Extension Developer** | Xây dựng connector thương mại hoặc nội bộ cho SME | Thiếu chuẩn chung về config schema, auth, trigger/action và approval card | Viết 1 package `.NET 10` chuẩn `IMeFlowPlugin` có sẵn UI schema tự sinh |

---

## 3. Core Modules & Functional Requirements

### 3.1. Bot Setup & Multi-Tenant Onboarding
- **FR-1.1 — Official Shared MeFlow Bot (30-Second Onboarding)**: Người dùng đăng nhập Portal qua Mezon OAuth2, chọn Clan/Workspace và mời Official MeFlow Bot vào Clan để chạy ngay không cần tạo app trên Developer Portal.
- **FR-1.2 — Bring Your Own (BYO) Enterprise Bot**: Doanh nghiệp gói Pro/Business có thể khai báo `BotId` + `BotToken` riêng để vận hành bot mang tên và avatar thương hiệu của công ty; `MezonBotPoolManager` quản lý vòng đời từng bot theo `TenantId`.
- **FR-1.3 — Shadow & Personal Identity Bridge**: Hỗ trợ nối phiên cá nhân thông qua `meflow-node` kết hợp Mezon Desktop MCP (`:3179`) cho các tác vụ cần ngữ cảnh hoặc phản hồi dưới danh nghĩa nhân sự cụ thể (khi được ủy quyền).

### 3.2. Visual Workflow Studio & SME Template Store
- **FR-2.1 — Drag-and-Drop Workflow Studio**: Tích hợp **Elsa Studio (Blazor)** cho phép kéo-thả Triggers, Conditions (`If`/`Switch`), Loops, Delays/Cron, Parallel (`Fork`/`Join`), và Actions; hỗ trợ versioning, publish/unpublish và xem execution timeline từng bước.
- **FR-2.2 — SME Template Store (1-Click Install)**: Bộ template dựng sẵn cho SME cài đặt bằng wizard điền biến cấu hình:
  1. **HR Nghỉ phép & Chấm công**: Nhân viên gửi request qua command/form trên Mezon → Manager nhận DM Card duyệt → Tự động cập nhật Google Sheet/HRMS & báo lại nhân viên.
  2. **Duyệt chi / Đề xuất mua hàng**: Tạo phiếu trên Mezon/Webhook → Kiểm tra hạn mức → Định tuyến nhiều cấp duyệt (Team Lead → Kế toán → Giám đốc) với Bookmark ngủ đông bền vững.
  3. **CRM Lead Alert & Auto-Draft**: Nhận webhook/email khách hàng mới → AI tóm tắt nhu cầu & soạn phản hồi nháp → Sale Manager sửa trực tiếp trên Mezon Form và bấm gửi.
  4. **DevOps & PR Review Copilot**: Bắt link PR GitHub/Azure DevOps → Đẩy xuống `meflow-node` chạy AI review trong git worktree → Trả verdict + summary về DM Tech Lead → Duyệt gửi review.
  5. **Email AI Triage**: Kết nối IMAP/SMTP hoặc Microsoft 365/Google Workspace → Phân loại thư rác/quan trọng → Đẩy cảnh báo kèm draft reply về Mezon.
  6. **IT Helpdesk / Incident Triage**: Bắt message báo lỗi hoặc webhook từ Grafana/Sentry → Tạo ticket Jira/Azure Boards + ping on-call trên Mezon.

### 3.3. 3-Tier SME Plugin & Integration System
- **FR-3.1 — Tier 1: No-Code Connectors**: Cấu hình trực tiếp trên UI cho **HTTP Webhook**, **REST/OpenAPI Caller**, **MCP Client** (gọi chuẩn Model Context Protocol server), **IMAP/SMTP**, **Slack**, **GitHub/GitLab/Azure DevOps**.
- **FR-3.2 — Tier 2: Low-Code Expressions & Data Mapping**: Hỗ trợ biểu thức **Liquid template** và **JavaScript sandbox (Jint)** để transform payload giữa các bước mà không cần viết C#.
- **FR-3.3 — Tier 3: Pro-Code `MeFlow.Plugin.Sdk` & On-Prem `meflow-node`**:
  - Mỗi plugin khai báo `PluginManifest` gồm `Triggers`, `Actions`, `ConfigSchema` (tự render form trên Blazor Portal) và `RequiredCapabilities`.
  - Doanh nghiệp tải binary/Docker `meflow-node`, chạy lệnh `meflow-node pair --token <node_token>` để kết nối outbound về Cloud Hub.
  - Hỗ trợ **Capability & Label Routing** (ví dụ: route job `erp.sync` tới node có nhãn `env:office-hanoi`) và cấu hình **Offline Policy** (`QueueUntilOnline`, `Fallback`, `FailFast`).

### 3.4. Human-in-the-Loop (HITL) Approval Center
- **FR-4.1 — Unified Interactive Cards**: Hỗ trợ render thẻ duyệt trên Mezon DM (Title, Badges, Fields, Inline Editable `Textarea`, Action Buttons) với tự động chunking theo giới hạn frame transport của Mezon (`3.2KB` / UTF-16 safe).
- **FR-4.2 — Two-Way Real-Time Sync**: Mọi thao tác (`Approve`, `Reject`, `Rework`, `Edit Draft`, `Archive`) từ **Mezon DM** hoặc **Web Portal Inbox** đều đồng bộ tức thì hai chiều qua SignalR và cập nhật thẻ DM in-place.
- **FR-4.3 — Persistent Elsa Bookmarks & Concurrency Lock**: Luồng duyệt có thể chờ nhiều giờ hoặc nhiều ngày (kể cả qua các lần restart server); trạng thái `PENDING -> PROCESSING -> COMPLETED` dùng atomic concurrency guard đảm bảo mỗi action gửi đi ngoài (gửi mail, chuyển tiền, reply PR) chỉ thực thi đúng 1 lần (**exactly-once side effect**).

### 3.5. Multi-Tenant Workspace, Secrets Vault & Quotas
- **FR-5.1 — Tenant & RBAC**: Phân quyền theo Workspace (`Owner`, `Admin`, `Builder`, `Approver`, `Viewer`).
- **FR-5.2 — Encrypted Secrets Vault**: Mọi token (BYO Bot Token, API Key, SMTP/DB connection string) được mã hóa tách biệt theo `TenantId`, không bao giờ trả nguyên văn ra API hay ghi vào execution logs.
- **FR-5.3 — Quotas & Packaging Tiers**:

| Gói | Đối tượng | Giới hạn gợi ý |
|-----|-----------|----------------|
| **Free** | Cá nhân / Thử nghiệm | 1 Shared Bot, 3 active workflows, 500 runs/tháng, 1 Edge Node, log 7 ngày |
| **Pro** | Team nhỏ / Startup | 1 BYO Bot, 25 active workflows, 10,000 runs/tháng, 3 Edge Nodes, log 30 ngày |
| **Business** | SME | Không giới hạn BYO Bots & workflows, 100,000 runs/tháng, 20 Edge Nodes, RBAC + Audit 1 năm |
| **Enterprise / Self-Host** | Doanh nghiệp lớn | Chạy Docker/K8s on-premise hoặc Azure riêng, Azure SQL/PostgreSQL riêng, SSO/OIDC |

---

## 4. Non-Functional Requirements (NFR)

1. **Strict Tenant Isolation**: Mọi bảng dữ liệu nghiệp vụ và Elsa store bắt buộc lọc theo `TenantId` ở tầng EF Core Global Query Filter và `Elsa.Tenants`; tuyệt đối không rò rỉ dữ liệu cross-tenant.
2. **Zero-Trust Workflow Sandboxing**:
   - **Tắt `C# Evaluator`** trên Cloud SaaS đối với tenant thường; chỉ cho phép Liquid và Jint JS với giới hạn timeout/memory/recursion.
   - Mọi lệnh shell/CLI/DB nội bộ chỉ chạy trên **`meflow-node` thuộc chính tenant đó**, không chạy trên Cloud Hub.
3. **Interaction Security (`ClientSupplied` Mitigation)**:
   - Theo mô hình bảo mật của `Mezon.Net.Sdk`, `ButtonInteraction.ActorTrust` có thể là `ClientSupplied`. Mọi action button ID phải gắn token ký HMAC hoặc ID ngẫu nhiên khó đoán (ULID) và kiểm tra chéo `TenantId` + `AllowedApproverUserIds` + trạng thái Bookmark trong DB trước khi thực thi.
4. **Reliability & Idempotency**: Transactional Outbox trên DB cho mọi Event/Job; Rocket Ride Idempotency Key chống chạy trùng khi chat platform gửi webhook/event lặp.
5. **Observability**: OpenTelemetry chuẩn xuất OTLP traces/logs (tương thích Blazo / Jaeger / Grafana Tempo) gắn `tenant_id`, `workflow_instance_id`, `correlation_id`, `node_id`.
6. **Availability Target**: Cloud Control Plane đạt ≥ 99.9% uptime cho gói Business; Edge Node tự reconnect với exponential backoff và tự kéo các job xếp hàng (`QueueUntilOnline`) sau khi online lại.

---

## 5. Phased Delivery Roadmap & Success Metrics

### Lộ trình phát triển
- **Phase 1 — Dogfood MVP (`Tenant #1`)**: Core `.NET 10` solution (`Mezon.NET` + `Elsa 3.10` + `EF Core` Postgres/SQLite + `SignalR` Hub↔Node + Blazor Cockpit & Elsa Studio) chạy thật cho 3 flow lõi (PR Review, Email Triage, Webhook/Approval).
- **Phase 2 — Closed Beta cho 5–10 SME / Team**: Onboarding Official Shared Bot + Mezon OAuth2, Template Store (HR/CRM/Expense), Encrypted Secrets Vault, RBAC cơ bản, Packaging Docker self-host.
- **Phase 3 — Public Launch & Plugin Marketplace**: Stripe/VNPay billing & quota metering, Redis backplane multi-replica, mở SDK cho bên thứ 3 xuất bản Connector (MISA, KiotViet, Lark, Zalo OA, Odoo).

### Chỉ số đo lường thành công (KPIs)
- **Time-to-First-Bot**: < 3 phút từ lúc đăng nhập Mezon tới lúc chạy thành công workflow mẫu đầu tiên.
- **Edge Node Pair Time**: < 60 giây để cài và kết nối `meflow-node` từ sau NAT doanh nghiệp.
- **Zero Duplicate Side-Effects**: 0% lỗi gửi trùng email/reply khi user bấm đúp nút duyệt hoặc reconnect mạng.
- **Beta Retention**: ≥ 60% team beta duy trì ít nhất 1 workflow chạy tự động hàng tuần sau 30 ngày.
