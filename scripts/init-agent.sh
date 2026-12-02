#!/usr/bin/env bash
set -euo pipefail

# Bootstrap local (gitignored) AI coding agent bindings from the single source of truth
# in AGENTS.md, .agents/skills/meflow-*, and .agents/agents/meflow-*.md.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

usage() {
  cat <<'EOF'
Usage: ./scripts/init-agent.sh <target> [--with-external]

Targets:
  antigravity   Verify native discovery (.agents/ + AGENTS.md)
  claude        Generate CLAUDE.md, .claude/skills/* symlinks, and .claude/agents/*
  omp           Generate .omp/agents/* (skills & AGENTS.md are discovered natively)
  opencode      Generate .opencode/skills/* symlinks and .opencode/agents/*
  all           Configure all supported harnesses above

Options:
  --with-external   Also install OpenSpec and Archify skills locally via npx
  -h, --help        Show this help message
EOF
}

TARGET=""
WITH_EXTERNAL=false

for arg in "$@"; do
  case "$arg" in
    antigravity|claude|omp|opencode|all)
      TARGET="$arg"
      ;;
    --with-external)
      WITH_EXTERNAL=true
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $arg" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ -z "$TARGET" ]]; then
  usage >&2
  exit 1
fi

cd "$REPO_ROOT"

# Split a canonical .agents/agents/<name>.md file into frontmatter and body.
# Injects harness-specific frontmatter lines before closing '---'.
render_agent_file() {
  local src="$1"
  local dest="$2"
  local harness="$3"
  local name
  name="$(basename "$src" .md)"

  local extra_fm=""
  case "$harness" in
    claude)
      if [[ "$name" == "meflow-security-qa-reviewer" ]]; then
        extra_fm="tools: Read, Grep, Glob, Bash"
      elif [[ "$name" == "meflow-architect-spec" ]]; then
        extra_fm="tools: Read, Grep, Glob, Write, Edit, Bash"
      fi
      ;;
    omp)
      if [[ "$name" == "meflow-security-qa-reviewer" ]]; then
        extra_fm="tools: read, find, grep, glob, bash"
      fi
      ;;
    opencode)
      if [[ "$name" == "meflow-security-qa-reviewer" ]]; then
        extra_fm=$'mode: subagent\npermission:\n  edit: deny\n  write: deny'
      else
        extra_fm="mode: subagent"
      fi
      ;;
  esac

  awk -v harness="$harness" -v extra="$extra_fm" '
    BEGIN { in_fm=0; fm_done=0 }
    NR==1 && $0=="---" { in_fm=1; print; next }
    in_fm && !fm_done && $0=="---" {
      if (extra != "") print extra
      in_fm=0; fm_done=1; print; next
    }
    in_fm && harness=="opencode" && $0 ~ /^name:/ { next }
    { print }
  ' "$src" > "$dest"
}

link_meflow_skills() {
  local dest_dir="$1"
  mkdir -p "$dest_dir"
  for s in "$REPO_ROOT"/.agents/skills/meflow-*; do
    [[ -d "$s" ]] || continue
    local sname
    sname="$(basename "$s")"
    ln -sfn "../../.agents/skills/$sname" "$dest_dir/$sname"
  done
}

init_antigravity() {
  echo "[antigravity] Native discovery ready: AGENTS.md, .agents/skills/meflow-*, .agents/agents/meflow-*.md"
}

init_claude() {
  cat > "$REPO_ROOT/CLAUDE.md" <<'EOF'
@AGENTS.md

## Claude Code Notes

- OpenSpec commands/skills are available once installed (see `docs/agent-setup.md`).
- MeFlow domain skills are linked under `.claude/skills/meflow-*`.
- Specialized subagents live in `.claude/agents/meflow-*.md` — route final verification through `meflow-security-qa-reviewer`.
EOF
  link_meflow_skills "$REPO_ROOT/.claude/skills"
  mkdir -p "$REPO_ROOT/.claude/agents"
  for a in "$REPO_ROOT"/.agents/agents/meflow-*.md; do
    render_agent_file "$a" "$REPO_ROOT/.claude/agents/$(basename "$a")" "claude"
  done
  echo "[claude] Generated CLAUDE.md, .claude/skills/meflow-*, and .claude/agents/meflow-*.md"
}

init_omp() {
  mkdir -p "$REPO_ROOT/.omp/agents"
  for a in "$REPO_ROOT"/.agents/agents/meflow-*.md; do
    render_agent_file "$a" "$REPO_ROOT/.omp/agents/$(basename "$a")" "omp"
  done
  echo "[omp] Generated .omp/agents/meflow-*.md (AGENTS.md and .agents/skills/meflow-* are discovered natively)"
}

init_opencode() {
  link_meflow_skills "$REPO_ROOT/.opencode/skills"
  mkdir -p "$REPO_ROOT/.opencode/agents"
  for a in "$REPO_ROOT"/.agents/agents/meflow-*.md; do
    render_agent_file "$a" "$REPO_ROOT/.opencode/agents/$(basename "$a")" "opencode"
  done
  echo "[opencode] Generated .opencode/skills/meflow-* and .opencode/agents/meflow-*.md"
}

case "$TARGET" in
  antigravity) init_antigravity ;;
  claude)      init_claude ;;
  omp)         init_omp ;;
  opencode)    init_opencode ;;
  all)
    init_antigravity
    init_claude
    init_omp
    init_opencode
    ;;
esac

if [[ "$WITH_EXTERNAL" == true ]]; then
  echo "Installing OpenSpec skills..."
  case "$TARGET" in
    antigravity) os_tools="antigravity,agents" ;;
    claude)      os_tools="claude,agents" ;;
    omp)         os_tools="oh-my-pi,agents" ;;
    opencode)    os_tools="opencode,agents" ;;
    all)         os_tools="antigravity,claude,oh-my-pi,opencode,agents" ;;
  esac
  openspec_args=(--tools "$os_tools" --scope project --no-animation --no-copilot-cloud)
  if [[ ! -f "$REPO_ROOT/openspec/config.yaml" ]]; then
    openspec_args+=(--language en)
  fi
  npx --yes @fission-ai/openspec@latest init "${openspec_args[@]}"

  echo "Installing Archify skills..."
  archify_agents=()
  case "$TARGET" in
    antigravity) archify_agents+=(--agent antigravity) ;;
    claude)      archify_agents+=(--agent claude-code) ;;
    omp)         archify_agents+=(--agent antigravity) ;;
    opencode)    archify_agents+=(--agent opencode) ;;
    all)         archify_agents+=(--agent antigravity --agent claude-code --agent opencode) ;;
  esac
  npx -y skills@latest add https://archify.si --skill archify --skill archify-pr "${archify_agents[@]}" --copy --yes
fi

echo "Done. All generated tool files are gitignored."
