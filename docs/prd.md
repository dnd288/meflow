# MeFlow — Product Requirements Document (PRD)

> **Product:** MeFlow (`https://github.com/dnd288/meflow`)
> **Category:** Multi-Tenant Mezon Bot & Workflow Automation SaaS for SMEs
> **Platform Stack:** `.NET 10` · `Mezon.NET` (`Mezon.Net.Sdk`) · `Elsa Workflows 3.10+` (`Elsa.Tenants`) · `Blazor WASM` · `PostgreSQL / Azure SQL / SQLite` · `SignalR`
> **Companion Project:** `mezon-assistant` (Open-source Go Personal Assistant Edition)

---

## 1. Executive Summary & Vision

**MeFlow** is a SaaS platform that enables small and medium enterprises (**SMEs**) using **Mezon** as their daily operational hub to **create bots, design automated workflows, and connect internal business software in minutes**.

Unlike general-purpose automation platforms (Zapier, n8n, Make) that often force businesses to open firewall ports, configure complex bot protocols manually, or push sensitive internal data to the cloud, **MeFlow** solves this with a **Mezon-First Hybrid Cloud** architecture:

1. **Cloud Control Plane (24/7)**: Centrally manages Mezon Bots (Official SaaS Bot or BYO Bot), Elsa Workflow Studio, Human-in-the-Loop Approval Center, Credentials Vault, and Multi-Tenant Workspaces.
2. **On-Prem / Desktop Edge Connector (`meflow-node`)**: A lightweight agent establishing outbound-only connections (HTTPS/SignalR `:443`, no inbound firewall ports required) installed on a company server or workstation to integrate directly with ERP, CRM, Accounting (MISA, Odoo), internal databases, Git repositories, Coding Agents (`agy`/`claude`/`pi`), or Mezon Desktop MCP—ensuring **sensitive data and source code never need to leave internal infrastructure**.

---

## 2. Target Personas & Use Cases

| Persona | Primary Goal | Current Pain Points | Value Delivered by MeFlow |
|---|---|---|---|
| **SME Owner / Ops Manager** | Automate approval workflows (leave requests, expenses, purchasing) and revenue/lead reports directly inside Mezon | Switching across disconnected apps, manual approvals lost in chat threads, lack of audit trail | Enable pre-built templates in 2 minutes; click `[Approve]` / `[Reject]` directly on Mezon DM cards |
| **Internal IT / Tech Lead** | Connect Mezon with GitHub/Azure DevOps, Jira, server alerting, and internal databases | Writing and maintaining bespoke bots, managing scattered tokens, opening firewall ports for webhooks | Deploy outbound `meflow-node` into private networks; build custom nodes using `MeFlow.Plugin.Sdk` |
| **Mezon End User (Employee)** | Submit requests, look up records, and receive task notifications through a familiar chat bot | Steep learning curve for complex commands, fragmented interfaces | Use slash/prefix commands, interactive forms, dropdowns, and buttons natively inside Mezon |
| **Plugin / Extension Developer** | Build commercial or internal connectors tailored for SMEs | Lack of standard conventions for config schemas, auth, triggers/actions, and approval cards | Build a single `.NET 10` package implementing `IMeFlowPlugin` with auto-generated UI forms |

---

## 3. Core Modules & Functional Requirements

### 3.1. Bot Setup & Multi-Tenant Onboarding
- **FR-1.1 — Official Shared MeFlow Bot (30-Second Onboarding)**: Users sign into the Portal via Mezon OAuth2, select a Clan/Workspace, and invite the Official MeFlow Bot into the Clan to run immediately without creating an app on the Developer Portal.
- **FR-1.2 — Bring Your Own (BYO) Enterprise Bot**: Pro/Business organizations can register their own `BotId` + `BotToken` to operate a bot branded with their company name and avatar; `MezonBotPoolManager` manages each bot's lifecycle isolated by `TenantId`.
- **FR-1.3 — Shadow & Personal Identity Bridge**: Supports bridging personal sessions through `meflow-node` combined with Mezon Desktop MCP (`:3179`) for workflows requiring personal context or delegated replies on behalf of specific team members.

### 3.2. Visual Workflow Studio & SME Template Store
- **FR-2.1 — Drag-and-Drop Workflow Studio**: Embeds **Elsa Studio (Blazor)** so builders can compose Triggers, Conditions (`If`/`Switch`), Loops, Delays/Cron, Parallel (`Fork`/`Join`), and Actions; supports versioning, publish/unpublish, and step-by-step execution timelines.
- **FR-2.2 — SME Template Store (1-Click Install)**: Pre-built SME templates installed via guided variable-configuration wizards:
  1. **HR Leave & Attendance**: Employees submit requests via Mezon command/form → Managers receive a DM approval card → Automatically updates Google Sheets/HRMS and notifies the employee.
  2. **Expense & Purchase Approval**: Submit requests via Mezon or webhook → Check spending thresholds → Route across multi-level approvers (Team Lead → Finance → Director) using durable suspended Bookmarks.
  3. **CRM Lead Alert & Auto-Draft**: Receive new customer webhooks/emails → AI summarizes intent and drafts a reply → Sales Manager edits inline on a Mezon form and clicks send.
  4. **DevOps & PR Review Copilot**: Capture a GitHub/Azure DevOps PR link → Dispatch to `meflow-node` to run AI review inside a git worktree → Return verdict + summary to Tech Lead DM → Approve to post the review.
  5. **Email AI Triage**: Connect IMAP/SMTP or Microsoft 365/Google Workspace → Classify spam vs. priority messages → Push alerts with draft replies to Mezon.
  6. **IT Helpdesk / Incident Triage**: Capture error reports or Grafana/Sentry webhooks → Create Jira/Azure Boards tickets and notify the on-call engineer on Mezon.

### 3.3. 3-Tier SME Plugin & Integration System
- **FR-3.1 — Tier 1: No-Code Connectors**: UI-configurable connectors for **HTTP Webhook**, **REST/OpenAPI Caller**, **MCP Client** (Model Context Protocol servers), **IMAP/SMTP**, **Slack**, and **GitHub/GitLab/Azure DevOps**.
- **FR-3.2 — Tier 2: Low-Code Expressions & Data Mapping**: Supports **Liquid templates** and **JavaScript sandbox (Jint)** expressions to transform payloads between steps without writing C#.
- **FR-3.3 — Tier 3: Pro-Code `MeFlow.Plugin.Sdk` & On-Prem `meflow-node`**:
  - Each plugin declares a `PluginManifest` containing `Triggers`, `Actions`, `ConfigSchema` (auto-rendering forms on the Blazor Portal), and `RequiredCapabilities`.
  - Organizations download the `meflow-node` binary/Docker image and run `meflow-node pair --token <node_token>` to establish an outbound connection to the Cloud Hub.
  - Supports **Capability & Label Routing** (e.g., routing `erp.sync` jobs to a node labeled `env:office-hanoi`) and configurable **Offline Policies** (`QueueUntilOnline`, `Fallback`, `FailFast`).

### 3.4. Human-in-the-Loop (HITL) Approval Center
- **FR-4.1 — Unified Interactive Cards**: Renders approval cards in Mezon DMs (Title, Badges, Fields, Inline Editable `Textarea`, Action Buttons) with automatic chunking compliant with Mezon's transport frame limit (`3.2KB` / UTF-16 safe).
- **FR-4.2 — Two-Way Real-Time Sync**: Every action (`Approve`, `Reject`, `Rework`, `Edit Draft`, `Archive`) triggered from **Mezon DM** or the **Web Portal Inbox** synchronizes bidirectionally in real time via SignalR and updates the DM card in-place.
- **FR-4.3 — Persistent Elsa Bookmarks & Concurrency Lock**: Approval flows can pause for hours or days (surviving server restarts); state transitions (`PENDING -> PROCESSING -> COMPLETED`) use an atomic concurrency guard to guarantee each external side effect (sending email, transferring funds, posting PR reviews) executes **exactly once**.

### 3.5. Multi-Tenant Workspace, Secrets Vault & Quotas
- **FR-5.1 — Tenant & RBAC**: Workspace role-based access control (`Owner`, `Admin`, `Builder`, `Approver`, `Viewer`).
- **FR-5.2 — Encrypted Secrets Vault**: All credentials (BYO Bot Tokens, API Keys, SMTP/DB connection strings) are encrypted per `TenantId` and are never returned in plaintext from APIs or written to execution logs.
- **FR-5.3 — Quotas & Packaging Tiers**:

| Plan | Target Audience | Suggested Limits |
|---|---|---|
| **Free** | Individuals / Evaluation | 1 Shared Bot, 3 active workflows, 500 runs/month, 1 Edge Node, 7-day log retention |
| **Pro** | Small Teams / Startups | 1 BYO Bot, 25 active workflows, 10,000 runs/month, 3 Edge Nodes, 30-day log retention |
| **Business** | SMEs | Unlimited BYO Bots & workflows, 100,000 runs/month, 20 Edge Nodes, RBAC + 1-year audit logs |
| **Enterprise / Self-Host** | Large Enterprises | Dedicated Docker/K8s on-premise or private Azure deployment, dedicated Azure SQL/PostgreSQL, SSO/OIDC |

---

## 4. Non-Functional Requirements (NFR)

1. **Strict Tenant Isolation (`NFR-1`)**: Every business data table and Elsa store MUST filter by `TenantId` at the EF Core Global Query Filter and `Elsa.Tenants` layers; zero cross-tenant data leakage.
2. **Zero-Trust Workflow Sandboxing (`NFR-2`)**:
   - **Disable `C# Evaluator`** on Cloud SaaS for tenant workflows; allow only Liquid and Jint JS with strict timeout, memory, and recursion limits.
   - All shell/CLI/internal DB commands execute exclusively on **`meflow-node` owned by that tenant**, never on Cloud Hub.
3. **Interaction Security (`ClientSupplied` Mitigation) (`NFR-3`)**:
   - Per `Mezon.Net.Sdk` specifications, `ButtonInteraction.ActorTrust` may be `ClientSupplied`. Every action button ID MUST carry an HMAC-signed token with an unpredictable ULID and cross-check `TenantId` + `AllowedApproverUserIds` + Bookmark state in the database before execution.
4. **Reliability & Idempotency (`NFR-4`)**: Database Transactional Outbox for all Events/Jobs and Idempotency Keys to prevent duplicate execution when chat platforms deliver duplicate webhooks or events.
5. **Observability (`NFR-5`)**: Standard OpenTelemetry OTLP traces/logs (compatible with Blazo / Jaeger / Grafana Tempo) tagged with `tenant_id`, `workflow_instance_id`, `correlation_id`, and `node_id`.
6. **Availability Target (`NFR-6`)**: Cloud Control Plane targets ≥ 99.9% uptime for Business plans; Edge Nodes auto-reconnect with exponential backoff and automatically drain queued jobs (`QueueUntilOnline`) once back online.

---

## 5. Phased Delivery Roadmap & Success Metrics

### Delivery Roadmap
- **Phase 1 — Dogfood MVP (`Tenant #1`)**: Core `.NET 10` solution (`Mezon.NET` + `Elsa 3.10` + `EF Core` Postgres/SQLite + `SignalR` Hub↔Node + Blazor Cockpit & Elsa Studio) running 3 production dogfood flows (PR Review, Email Triage, Webhook/Approval).
- **Phase 2 — Closed Beta for 5–10 SMEs / Teams**: Official Shared Bot + Mezon OAuth2 onboarding, Template Store (HR/CRM/Expense), Encrypted Secrets Vault, foundational RBAC, and Docker self-host packaging.
- **Phase 3 — Public Launch & Plugin Marketplace**: Stripe/VNPay billing & quota metering, multi-replica Redis backplane, and an open SDK for third-party Connectors (MISA, KiotViet, Lark, Zalo OA, Odoo).

### Key Success Metrics (KPIs)
- **Time-to-First-Bot**: < 3 minutes from Mezon login to running the first sample workflow successfully.
- **Edge Node Pair Time**: < 60 seconds to install and pair `meflow-node` behind an enterprise NAT.
- **Zero Duplicate Side-Effects**: 0% duplicate emails or PR replies when users double-click approval buttons or experience network reconnects.
- **Beta Retention**: ≥ 60% of beta teams maintain at least 1 active automated workflow running weekly after 30 days.
