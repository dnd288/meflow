# MeFlow

> **Nền tảng SaaS tự động hoá Workflow & Bot cho Doanh nghiệp vừa và nhỏ (SMB)** — xây dựng xoay quanh **Mezon**, kết nối nhanh hệ thống nội bộ (ERP, CRM, Git, Email, Ticket) thông qua **Elsa Workflows**, **SignalR Edge Nodes** và cơ chế **Plugin mở rộng**.

---

## Tổng quan Công nghệ

- **Backend / Worker**: `.NET 10`, ASP.NET Core Web API
- **Mezon Integration**: [`Mezon.NET`](https://github.com/huy-buidoanquang/Mezon.NET) (Bot SDK & Dual/Socket Gateway)
- **Workflow Engine**: `Elsa Workflows 3.10+` (`Elsa.Tenants` cho Multi-tenancy)
- **Persistence**: `EF Core 10` hỗ trợ linh hoạt **SQLite** (self-host/dev), **PostgreSQL**, và **Azure SQL** (SaaS Cloud)
- **Edge / Hybrid Execution**: `SignalR` Cloud Hub ↔ On-Premises / Desktop `meflow-node` agent
- **Frontend**: `Blazor WebAssembly` + `Elsa Studio` (Visual Workflow Builder & Tenant Console)

---

## Phân biệt MeFlow SaaS vs Mezon Assistant

| | **MeFlow** *(repo này)* | **Mezon Assistant** |
| --- | --- | --- |
| **Đối tượng** | Doanh nghiệp SMB / Team nhiều phòng ban (Multi-tenant SaaS) | Cá nhân / Developer đơn lẻ |
| **Stack** | `.NET 10` + `Mezon.NET` + `Elsa Workflows` + `Blazor WASM` | Go Daemon + Embedded ES Modules + `skills/` cho Coding Agent |
| **Triển khai** | Cloud SaaS + Hybrid `meflow-node` kết nối mạng nội bộ | 1 binary chạy local / homelab |

---

## Tài liệu thiết kế (Design Docs)

- **[Product Requirements Document (PRD)](docs/prd.md)** — Bài toán, chân dung khách hàng SMB, yêu cầu chức năng (Bot Factory, Visual Workflow, Plugin Marketplace, Edge Node, Human-in-the-Loop), NFRs & lộ trình sản phẩm.
- **[Kiến trúc Hệ thống (System Architecture)](docs/architecture.md)** — Kiến trúc phân tầng, Multi-tenancy với `Elsa.Tenants`, `EF Core 10`, cơ chế Cloud-Edge `SignalR`, Plugin SDK, và mô hình bảo mật.
