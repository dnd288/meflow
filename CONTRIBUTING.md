# Contributing to MeFlow

Thank you for contributing to **MeFlow**. MeFlow follows an **Issue-First + Spec-Driven Development** workflow powered by [OpenSpec](https://github.com/Fission-AI/OpenSpec).

---

## 1. Open an Issue First

Every change starts from a GitHub Issue using our structured forms under [New Issue](https://github.com/dnd288/meflow/issues/new/choose):

- **OpenSpec Change Proposal**: Track a roadmap capability or spec-driven change mapped 1:1 to `openspec/changes/<change-id>/`.
- **Feature Request**: Propose a new capability or improvement. Describe the problem, target persona, execution surface (Cloud Control Plane vs. `meflow-node`), and trade-offs before jumping to implementation.
- **Bug Report**: Provide what you were trying to do, actual vs. expected behavior, minimal reproduction steps, deployment/database/bot context, and a redacted agent trace if AI-assisted.
- **Docs**: Report inaccuracies or missing details in `docs/prd.md`, `docs/architecture.md`, `openspec/specs/`, or `README.md`.

If an AI coding agent drafted an issue or PR for you, read it through carefully, verify all claims and redacted secrets, and name the agent and model in the form.

---

## 2. Triage & Approval

Maintainers triage new issues (`needs-triage` → `approved`), assign a Phase milestone (`Phase 1: Dogfood MVP`, `Phase 2: Closed Beta`, `Phase 3: Public Launch & Marketplace`), and confirm the target capability path in [openspec/specs/README.md](openspec/specs/README.md).

---

## 3. Pull Request Workflows

### A. Feature / Capability Change (2-PR Flow)

Once the issue is `approved`:

1. **PR #1 — OpenSpec Proposal (`Part of #<issue>`)**
   - Contains **only** files under `openspec/changes/<change-id>/` (`proposal.md`, delta `specs/**/spec.md`, `design.md`, `tasks.md`).
   - Write `Part of #<issue>` in the PR description so the tracking issue remains open.
   - Must pass `npx --yes @fission-ai/openspec@latest validate --all`.
2. **PR #2 — Implementation (`Closes #<issue>`)**
   - Implements the approved design and tasks, adds Unit and Testcontainers Integration tests, and checks off `- [x]` items in `openspec/changes/<change-id>/tasks.md`.
   - Write `Closes #<issue>` in the PR description.
3. **Archive**
   - Once implemented and verified, run `openspec archive <change-id>` to merge delta specs into `openspec/specs/` and move the change into `openspec/changes/archive/`.

### B. Bug Fix or Documentation Change (1-PR Flow)

- Open a single PR with `Closes #<issue>` in the description.
- Do not modify `openspec/` unless the fix changes a documented behavioral contract.

---

## 4. Local Development & Verification

Prerequisites: `.NET 10 SDK`, `Node.js >= 22`, `Docker` (for Testcontainers PostgreSQL/Redis integration tests), and `gh` CLI (optional, for issue/PR sync). For AI coding agent setup (Antigravity, Claude Code, OMP, OpenCode, OpenSpec, Archify), see [docs/agent-setup.md](docs/agent-setup.md).

```bash
# Restore and build the .NET 10 solution
dotnet build

# Run unit and integration tests
dotnet test

# Validate all OpenSpec specs and active changes
npx --yes @fission-ai/openspec@latest validate --all
```

---

## 5. PR Checklist

- Branch off `main` using a descriptive branch name (e.g., `spec/<change-id>`, `feat/<change-id>`, `fix/<issue>-<slug>`).
- Use Conventional Commit PR titles: `spec(scope): ...`, `feat(scope): ...`, `fix(scope): ...`, `docs(scope): ...`.
- Verify all Non-Negotiable Security & Architecture Invariants in [AGENTS.md](AGENTS.md) (Tenant Isolation, Disabled C# Evaluator, 3-Layer Mezon Interaction Guard, Plugin DAG, Secret Redaction).
- If AI-assisted, state the coding agent and model used and verify all test output yourself.
