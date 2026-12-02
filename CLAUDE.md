@AGENTS.md

## Claude Code Notes

- OpenSpec commands/skills are available via `/openspec-explore`, `/openspec-propose`, `/openspec-apply-change`, `/openspec-update-change`, `/openspec-sync-specs`, and `/openspec-archive-change` (plus `meflow-*` skills under `.claude/skills/`).
- Specialized MeFlow subagents live in `.claude/agents/meflow-*.md` — delegate domain work to them and always route final verification through `meflow-security-qa-reviewer`.
