<!--
Every PR links a tracked GitHub Issue (see CONTRIBUTING.md).
- OpenSpec Proposal PR (only files under openspec/changes/<change-id>/): write `Part of #123` so the issue stays open.
- Implementation, Bug Fix, or Docs PR: write `Closes #123`.
-->

Part of #
<!-- OR: Closes # -->

## What this changes

<!-- What was wrong or missing, and what this PR changes. -->

## OpenSpec Change

- **Change ID**: `openspec/changes/<change-id>/` (or `N/A — bug/docs`)
- **Target Capability**: `<domain>/<capability>` (from `openspec/specs/README.md`)

## How you verified it

<!--
Paste exact commands run and observed results (e.g., failing-then-passing tests, Testcontainers output, openspec validate).
-->

```bash
dotnet build
dotnet test
npx --yes @fission-ai/openspec@latest validate --all
```

---

- [ ] Updated `openspec/changes/<change-id>/tasks.md` checkboxes (`[x]`) for completed tasks (if applicable)
- [ ] Verified **Tenant Isolation (`NFR-1`)** and **Zero-Trust Sandbox (`NFR-2`: C# Evaluator disabled)**
- [ ] Verified **Mezon `ClientSupplied` 3-layer guard (`NFR-3`)** and **no plaintext secrets** in APIs/logs (if applicable)
- [ ] If a coding agent wrote this, named the agent and model above and verified all test output myself
