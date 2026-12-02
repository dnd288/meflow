# MeFlow Capability Map

> Canonical inventory of living specifications under `openspec/specs/`.
> Always reuse these exact `<domain>/<capability>` paths in OpenSpec proposals and delta specs (`openspec/changes/<id>/specs/<domain>/<capability>/spec.md`).

| Domain | Capability Path | PRD / NFR Coverage | Primary Components |
|---|---|---|---|
| **Tenancy** | `tenancy/tenant-isolation` | FR-5.1, NFR-1 | `MeFlow.Core`, `MeFlow.Persistence`, `MeFlow.Workflows.Elsa`, `MeFlow.Hub` |
| **Tenancy** | `tenancy/secrets-vault` | FR-5.2 | `MeFlow.Core`, `MeFlow.Persistence`, `MeFlow.Hub` |
| **Tenancy** | `tenancy/quotas-billing` | FR-5.3 | `MeFlow.Core`, `MeFlow.Persistence`, `MeFlow.Hub` |
| **Mezon** | `mezon/bot-pool` | FR-1.1, FR-1.2, FR-1.3 | `MeFlow.Mezon`, `MeFlow.Core`, `MeFlow.Hub` |
| **Mezon** | `mezon/interactive-cards` | FR-4.1, NFR-3 | `MeFlow.Mezon`, `MeFlow.Core` |
| **Workflows** | `workflows/elsa-runtime` | FR-2.1, NFR-2 | `MeFlow.Workflows.Elsa`, `MeFlow.Hub` |
| **Workflows** | `workflows/template-store` | FR-2.2 | `MeFlow.Workflows.Elsa`, `MeFlow.Core`, `MeFlow.Web.Client` |
| **HITL** | `hitl/approval-center` | FR-4.2, FR-4.3, NFR-4 | `MeFlow.Core`, `MeFlow.Mezon`, `MeFlow.Workflows.Elsa`, `MeFlow.Web.Client` |
| **Edge** | `edge/node-protocol` | FR-3.3, NFR-6 | `MeFlow.Protocol`, `MeFlow.Core`, `MeFlow.Hub`, `MeFlow.Node` |
| **Plugins** | `plugins/plugin-sdk` | FR-3.1, FR-3.2, FR-3.3 | `MeFlow.Abstractions`, `src/Plugins/*`, `MeFlow.Node`, `MeFlow.Hub` |
| **Portal** | `portal/web-console` | FR-2.1, FR-4.2 | `MeFlow.Web.Client`, `MeFlow.Hub` |
| **Observability** | `observability/telemetry` | NFR-5 | `MeFlow.Hub`, `MeFlow.Node`, `MeFlow.Core`, `MeFlow.Workflows.Elsa` |

## Adding a New Capability

Only introduce a new capability path when behavior does not cohesively fit any row above:
1. Choose a durable kebab-case `<domain>/<capability>` name (representing system behavior, not a one-off task).
2. Propose the new path in `openspec/changes/<change-id>/proposal.md` under **New Capabilities**.
3. Update this table once the change is archived into `openspec/specs/`.
