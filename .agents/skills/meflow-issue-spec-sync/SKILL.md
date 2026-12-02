---
name: meflow-issue-spec-sync
description: >-
  Synchronize OpenSpec changes in openspec/changes/ with GitHub Issues, PRs,
  milestones, and lifecycle labels on dnd288/meflow via the gh CLI. Use when
  creating or triaging MeFlow issues, linking proposal.md to an issue, opening
  Proposal or Implementation PRs, posting tasks.md progress, or archiving specs.
---

# MeFlow Issue & OpenSpec Sync

This skill maintains a 1:1 traceability loop between GitHub Issues on `dnd288/meflow` and OpenSpec artifacts under `openspec/changes/<change-id>/`.

Reference for exact label names, colors, and transitions: [labels-and-lifecycle.md](./references/labels-and-lifecycle.md).

## 1. Before Starting a New Change

1. Search existing open and closed issues to avoid duplicates:
   ```bash
   gh issue list --repo dnd288/meflow --state all --limit 50
   ```
2. Check existing specs and active changes:
   ```bash
   npx --yes @fission-ai/openspec@latest list --specs
   npx --yes @fission-ai/openspec@latest list
   ```
3. Confirm the target `<domain>/<capability>` path exists in `openspec/specs/README.md`.
4. If no issue exists yet, create one using the `OpenSpec Change Proposal` structure (or ask a maintainer to approve an existing `Feature request`), set the Phase milestone (`Phase 1: Dogfood MVP`, `Phase 2: Closed Beta`, or `Phase 3: Public Launch & Marketplace`), and apply `spec` + `phase:*` + `area:*` labels.

## 2. Proposal Phase (`Part of #<issue>`)

1. Author the OpenSpec change under `openspec/changes/<change-id>/` (`proposal.md`, `specs/<domain>/<capability>/spec.md`, `design.md`, `tasks.md`).
2. Put `GitHub Issue: #<issue>` in the `proposal.md` header or **Impact** section.
3. Validate locally:
   ```bash
   npx --yes @fission-ai/openspec@latest validate "<change-id>"
   ```
4. Open **PR #1 (Proposal PR)** containing **only** `openspec/changes/<change-id>/**`:
   - Title: `spec(<scope>): <short summary>`
   - Body must include `Part of #<issue>` (never `Closes #` in PR #1 so the issue stays open).
5. Update issue labels:
   ```bash
   gh issue edit <issue> --repo dnd288/meflow --remove-label "needs-triage" --add-label "approved,openspec:proposal"
   ```

## 3. Implementation Phase (`Closes #<issue>`)

1. Once PR #1 is approved/merged, transition the issue label:
   ```bash
   gh issue edit <issue> --repo dnd288/meflow --remove-label "openspec:proposal" --add-label "openspec:in-progress"
   ```
2. As task groups in `tasks.md` are completed and verified (`[x]`), post concise progress snapshots to the tracking issue when hitting milestones or handoffs:
   ```bash
   gh issue comment <issue> --repo dnd288/meflow --body "Progress update for \`<change-id>\`: completed task group X/Y; tests passing."
   ```
3. Before opening **PR #2 (Implementation PR)**, confirm `dotnet build`, `dotnet test`, and `npx --yes @fission-ai/openspec@latest validate --all` pass.
4. Open PR #2 with `Closes #<issue>` in the PR body and update labels when verified:
   ```bash
   gh issue edit <issue> --repo dnd288/meflow --remove-label "openspec:in-progress" --add-label "openspec:verified"
   ```

## 4. Archive Phase

1. Run `openspec archive "<change-id>"` (or the `openspec-archive-change` skill) so delta specs merge into `openspec/specs/` and the change moves to `openspec/changes/archive/`.
2. Update the issue label and post the archive link:
   ```bash
   gh issue edit <issue> --repo dnd288/meflow --remove-label "openspec:verified" --add-label "openspec:archived"
   ```
3. If the issue tracks a sub-item of a Phase Epic, check off `- [x] #<issue>` on the parent Epic issue.

## Verification

- `npx --yes @fission-ai/openspec@latest validate --all` exits `0`.
- `gh issue view <issue> --repo dnd288/meflow --json labels,milestone,state` shows the expected lifecycle label and milestone.
