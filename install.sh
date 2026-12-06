#!/usr/bin/env bash
# Portable AI agent skills, rules, subagents & hooks installer.
# Supports Antigravity/Gemini (~/.gemini), Claude Code (~/.claude), and Codex (~/.agents, ~/.codex).
#
# Usage:
#   ./install.sh [OPTIONS]
#
# Options:
#   --agent LIST        Target agents: gemini, claude, codex, or all (comma-separated or repeatable)
#   --skills LIST       Comma-separated skill names, or 'all' (default: all)
#   --non-interactive   Run without TUI or interactive prompts
#   --plain             Classic line-by-line output instead of Zen TUI
#   --uninstall         Remove ONLY symlinks, blocks, hooks & doctor check owned by agent-skills
#   --demo              Preview the Zen TUI without modifying the system
#   --worker            Internal flag used by bin/install-tui.py
#   -h, --help          Show this help
set -uo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_MERGE="$REPO_DIR/bin/config-merge.py"
TUI_SCRIPT="$REPO_DIR/bin/install-tui.py"
DOCTOR_BIN="$REPO_DIR/bin/agent-skills-doctor"

XDG_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_STATE="${XDG_STATE_HOME:-$HOME/.local/state}"
BACKUP_ROOT="$XDG_STATE/agent-skills/backup/$(date +%Y%m%d-%H%M%S)"

usage() {
  cat <<'EOF'
Usage: install.sh [OPTIONS]

Install or uninstall portable AI agent skills, subagents, rules, and hooks
non-destructively into Antigravity/Gemini, Claude Code, and Codex.

Options:
  --agent LIST        Target agents: gemini, claude, codex, or all
                      (comma-separated or repeatable; default: auto-detect)
  --skills LIST       Comma-separated skill names or 'all' (default: all)
  --non-interactive   Run without prompts (plain output)
  --plain             Classic line-by-line output instead of Zen TUI
  --uninstall         Remove ONLY entries owned by agent-skills
  --demo              Preview the Zen TUI without modifying the system
  --worker            Internal worker mode invoked by bin/install-tui.py
  -h, --help          Show this help
EOF
}

PLAIN_FLAG=0
WORKER_FLAG=0
DEMO_FLAG=0
NONINTERACTIVE_FLAG=0
UNINSTALL_FLAG=0
AGENT_ARG=""
SKILLS_ARG=""
RAW_ARGS=()

while [ "$#" -gt 0 ]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    --plain)
      PLAIN_FLAG=1
      ;;
    --worker)
      WORKER_FLAG=1
      ;;
    --demo)
      DEMO_FLAG=1
      ;;
    --non-interactive)
      NONINTERACTIVE_FLAG=1
      PLAIN_FLAG=1
      ;;
    --uninstall)
      UNINSTALL_FLAG=1
      RAW_ARGS+=("--uninstall")
      ;;
    --agent)
      shift
      [ "$#" -gt 0 ] || { printf 'install.sh: --agent requires a value\n' >&2; exit 2; }
      AGENT_ARG="${AGENT_ARG:+$AGENT_ARG,}$1"
      RAW_ARGS+=("--agent" "$1")
      ;;
    --agent=*)
      val="${1#--agent=}"
      AGENT_ARG="${AGENT_ARG:+$AGENT_ARG,}$val"
      RAW_ARGS+=("--agent" "$val")
      ;;
    --skills)
      shift
      [ "$#" -gt 0 ] || { printf 'install.sh: --skills requires a value\n' >&2; exit 2; }
      SKILLS_ARG="${SKILLS_ARG:+$SKILLS_ARG,}$1"
      RAW_ARGS+=("--skills" "$1")
      ;;
    --skills=*)
      val="${1#--skills=}"
      SKILLS_ARG="${SKILLS_ARG:+$SKILLS_ARG,}$val"
      RAW_ARGS+=("--skills" "$val")
      ;;
    *)
      printf 'install.sh: unknown option: %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done

if [ "${AGENT_SKILLS_PLAIN:-0}" = "1" ]; then PLAIN_FLAG=1; fi
if [ "${AGENT_SKILLS_NONINTERACTIVE:-0}" = "1" ]; then
  NONINTERACTIVE_FLAG=1
  PLAIN_FLAG=1
fi

if [ "$DEMO_FLAG" = 1 ]; then
  command -v python3 >/dev/null 2>&1 || { printf 'python3 is required for --demo\n' >&2; exit 1; }
  [ -f "$TUI_SCRIPT" ] || { printf 'Zen TUI script not found at %s\n' "$TUI_SCRIPT" >&2; exit 1; }
  exec python3 "$TUI_SCRIPT" \
    --title "agent-skills" \
    --subtitle "Portable AI agent skills, rules & subagents" \
    --demo
fi

# Auto-launch the full-screen Zen TUI for interactive terminal sessions unless disabled.
if [ "$WORKER_FLAG" = 0 ] && [ "$PLAIN_FLAG" = 0 ] && [ "$NONINTERACTIVE_FLAG" = 0 ] && \
   [ -t 1 ] && (: </dev/tty) 2>/dev/null && \
   command -v python3 >/dev/null 2>&1 && [ -f "$TUI_SCRIPT" ]; then
  if [ "${#RAW_ARGS[@]}" -gt 0 ]; then
    exec python3 "$TUI_SCRIPT" \
      --title "agent-skills" \
      --subtitle "Portable AI agent skills, rules & subagents" \
      --log-name "agent-skills" \
      --worker "$REPO_DIR/install.sh" \
      -- "${RAW_ARGS[@]}"
  else
    exec python3 "$TUI_SCRIPT" \
      --title "agent-skills" \
      --subtitle "Portable AI agent skills, rules & subagents" \
      --log-name "agent-skills" \
      --worker "$REPO_DIR/install.sh"
  fi
fi

command -v python3 >/dev/null 2>&1 || { printf 'install.sh: python3 is required\n' >&2; exit 1; }

# ---------------------------------------------------------------- TUI protocol

EVENT_FD="${TUI_EVENT_FD:-${DOTFILES_EVENT_FD:-}}"
REPLY_FD="${TUI_REPLY_FD:-${DOTFILES_REPLY_FD:-}}"
TUI_MODE=0
if [ "$WORKER_FLAG" = 1 ] && [ -n "$EVENT_FD" ] && [ -n "$REPLY_FD" ]; then
  case "$EVENT_FD:$REPLY_FD" in
    *[!0-9:]*) ;;
    *) TUI_MODE=1 ;;
  esac
fi

if [ -t 1 ] && [ "$TUI_MODE" = 0 ]; then
  B=$'\033[1m' DIM=$'\033[2m' G=$'\033[32m' Y=$'\033[33m' C=$'\033[36m' R=$'\033[31m' N=$'\033[0m'
else
  B="" DIM="" G="" Y="" C="" R="" N=""
fi

WARN_COUNT=0
MANUAL_TITLES=()
MANUAL_STEPS=()
MANUAL_VERIFIES=()

json_esc() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//$'\t'/\\t}"
  s="${s//$'\r'/\\r}"
  s="${s//$'\n'/\\n}"
  printf '%s' "$s"
}

emit() {
  [ "$TUI_MODE" = 1 ] || return 0
  eval "printf '%s\n' \"\$1\" >&$EVENT_FD"
}

tui_reply() {
  local line=""
  eval "IFS= read -r line <&$REPLY_FD" || return 1
  printf '%s' "$line"
}

tui_init() {
  local steps_json="$1"
  if [ "$TUI_MODE" = 1 ]; then
    emit "{\"type\":\"init\",\"steps\":$steps_json}"
  fi
}

tui_step() {
  local idx="$1" title="$2"
  if [ "$TUI_MODE" = 1 ]; then
    emit "{\"type\":\"step\",\"index\":$idx,\"title\":\"$(json_esc "$title")\"}"
  else
    printf '\n%s[%d] %s%s\n' "$B$C" "$((idx + 1))" "$title" "$N"
  fi
}

tui_task_start() {
  local name="$1"
  if [ "$TUI_MODE" = 1 ]; then
    emit "{\"type\":\"task_start\",\"name\":\"$(json_esc "$name")\"}"
  else
    printf '  %s·%s %s\n' "$DIM" "$N" "$name"
  fi
}

tui_task_done() {
  local name="$1" note="${2:-}"
  if [ "$TUI_MODE" = 1 ]; then
    emit "{\"type\":\"task_done\",\"name\":\"$(json_esc "$name")\",\"note\":\"$(json_esc "$note")\"}"
  else
    if [ -n "$note" ]; then
      printf '  %s✓%s %s %s(%s)%s\n' "$G" "$N" "$name" "$DIM" "$note" "$N"
    else
      printf '  %s✓%s %s\n' "$G" "$N" "$name"
    fi
  fi
}

tui_task_warn() {
  local name="$1" note="${2:-}"
  WARN_COUNT=$((WARN_COUNT + 1))
  if [ "$TUI_MODE" = 1 ]; then
    emit "{\"type\":\"task_warn\",\"name\":\"$(json_esc "$name")\",\"note\":\"$(json_esc "$note")\"}"
  else
    printf '  %s!%s %s%s\n' "$Y" "$N" "$name" "${note:+: $note}"
  fi
}

tui_task_skip() {
  local name="$1" note="${2:-}"
  if [ "$TUI_MODE" = 1 ]; then
    emit "{\"type\":\"task_skip\",\"name\":\"$(json_esc "$name")\",\"note\":\"$(json_esc "$note")\"}"
  else
    printf '  %s-%s %s%s\n' "$DIM" "$N" "$name" "${note:+ ($note)}"
  fi
}

tui_detail() {
  if [ "$TUI_MODE" = 1 ]; then
    emit "{\"type\":\"detail\",\"text\":\"$(json_esc "$1")\"}"
  fi
}

add_manual_action() {
  local title="$1" verify="$2"
  shift 2
  MANUAL_TITLES+=("$title")
  MANUAL_VERIFIES+=("$verify")
  local joined="" s
  for s in "$@"; do
    joined="${joined}${joined:+$'\n'}$s"
  done
  MANUAL_STEPS+=("$joined")

  if [ "$TUI_MODE" = 1 ]; then
    local payload
    payload="$(python3 -B -c '
import json, sys
title, verify, steps = sys.argv[1], sys.argv[2], sys.argv[3:]
print(json.dumps({"type": "manual_action", "title": title, "steps": steps, "verify": verify}))
' "$title" "$verify" "$@")"
    emit "$payload"
  fi
}

print_plain_manual_actions() {
  [ "$TUI_MODE" = 0 ] || return 0
  [ "${#MANUAL_TITLES[@]}" -gt 0 ] || return 0
  printf '\n%s============================================================%s\n' "$B$Y" "$N"
  printf '%s  MANUAL STEPS REMAINING%s\n' "$B$Y" "$N"
  printf '%s============================================================%s\n' "$B$Y" "$N"
  local i line
  for i in "${!MANUAL_TITLES[@]}"; do
    printf '\n  %s%d. %s%s\n' "$B$Y" "$((i + 1))" "${MANUAL_TITLES[$i]}" "$N"
    while IFS= read -r line; do
      [ -n "$line" ] && printf '     • %s\n' "$line"
    done <<<"${MANUAL_STEPS[$i]}"
    if [ -n "${MANUAL_VERIFIES[$i]}" ]; then
      printf '     %sVerify: %s%s\n' "$DIM" "${MANUAL_VERIFIES[$i]}" "$N"
    fi
  done
  printf '\n%s============================================================%s\n' "$B$Y" "$N"
}

tui_finish() {
  local ok_flag="$1" summary="$2"
  if [ "$TUI_MODE" = 1 ]; then
    local payload
    payload="$(python3 -B -c '
import json, sys
ok = sys.argv[1] == "1"
summary = sys.argv[2]
if ok:
    print(json.dumps({"type": "done", "next": summary}))
else:
    print(json.dumps({"type": "fail", "msg": summary}))
' "$ok_flag" "$summary")"
    emit "$payload"
  else
    print_plain_manual_actions
    if [ "$ok_flag" = "1" ]; then
      printf '\n%s✓ %s%s\n' "$B$G" "$summary" "$N"
    else
      printf '\n%s! %s%s\n' "$B$R" "$summary" "$N" >&2
    fi
  fi
}

# ---------------------------------------------------------------- Helpers

is_owned_link() {
  local dest="$1" prefix="$2"
  [ -L "$dest" ] || return 1
  local target
  target="$(readlink "$dest")"
  case "$target" in
    "$prefix"/*|"$prefix") return 0 ;;
  esac
  return 1
}

backup_existing() {
  local path="$1"
  mkdir -p "$BACKUP_ROOT"
  local rel="${path#"$HOME"/}"
  local dst="$BACKUP_ROOT/$rel"
  mkdir -p "$(dirname "$dst")"
  mv "$path" "$dst"
}

# Ensure a parent directory (e.g. ~/.gemini/config/skills) is a REAL directory,
# never a legacy whole-directory symlink. If it is a symlink to another dir,
# convert it to a real directory and preserve non-conflicting sibling symlinks
# without mutating the old symlink target.
ensure_real_dir() {
  local dir="$1" own_source_dir="${2:-}"
  if [ -L "$dir" ]; then
    local old_target entry name
    old_target="$(readlink "$dir")"
    rm "$dir"
    mkdir -p "$dir"
    if [ -d "$old_target" ]; then
      for entry in "$old_target"/*; do
        [ -e "$entry" ] || continue
        name="$(basename "$entry")"
        if [ -n "$own_source_dir" ] && [ -e "$own_source_dir/$name" ]; then
          continue
        fi
        ln -sfn "$entry" "$dir/$name"
      done
    fi
  else
    mkdir -p "$dir"
  fi
}

safe_link() {
  local src="$1" dest="$2"
  mkdir -p "$(dirname "$dest")"
  if [ -L "$dest" ]; then
    if [ "$(readlink "$dest")" = "$src" ]; then
      return 0
    fi
    rm "$dest"
  elif [ -e "$dest" ]; then
    backup_existing "$dest"
  fi
  ln -s "$src" "$dest"
}

discover_all_skills() {
  local d
  ALL_SKILLS=()
  for d in "$REPO_DIR"/skills/*/; do
    [ -d "$d" ] || continue
    ALL_SKILLS+=("$(basename "$d")")
  done
}

detect_installed_agents() {
  DETECTED_AGENTS=()
  local only_dirs="${AGENT_SKILLS_DETECT_ONLY_DIRS:-0}"
  if [ -d "$HOME/.gemini" ] || { [ "$only_dirs" != "1" ] && { command -v agy >/dev/null 2>&1 || [ -d "/Applications/Antigravity.app" ]; }; }; then
    DETECTED_AGENTS+=("gemini")
  fi
  if [ -d "$HOME/.claude" ] || { [ "$only_dirs" != "1" ] && command -v claude >/dev/null 2>&1; }; then
    DETECTED_AGENTS+=("claude")
  fi
  if [ -d "$HOME/.codex" ] || [ -d "$HOME/.agents" ] || { [ "$only_dirs" != "1" ] && command -v codex >/dev/null 2>&1; }; then
    DETECTED_AGENTS+=("codex")
  fi
}

parse_agent_list() {
  local raw="$1" item
  SELECTED_AGENTS=()
  local IFS=','
  for item in $raw; do
    item="${item//[[:space:]]/}"
    case "$item" in
      "") ;;
      all)
        SELECTED_AGENTS=("gemini" "claude" "codex")
        return 0
        ;;
      gemini|claude|codex)
        local seen=0 a
        for a in "${SELECTED_AGENTS[@]+"${SELECTED_AGENTS[@]}"}"; do
          [ "$a" = "$item" ] && seen=1
        done
        [ "$seen" = 0 ] && SELECTED_AGENTS+=("$item")
        ;;
      *)
        printf 'install.sh: invalid agent %q (expected gemini, claude, codex, or all)\n' "$item" >&2
        exit 2
        ;;
    esac
  done
}

parse_skill_list() {
  local raw="$1" item found s
  SELECTED_SKILLS=()
  if [ -z "$raw" ] || [ "$raw" = "all" ]; then
    SELECTED_SKILLS=("${ALL_SKILLS[@]}")
    return 0
  fi
  local IFS=','
  for item in $raw; do
    item="${item//[[:space:]]/}"
    [ -n "$item" ] || continue
    if [ "$item" = "all" ]; then
      SELECTED_SKILLS=("${ALL_SKILLS[@]}")
      return 0
    fi
    found=0
    for s in "${ALL_SKILLS[@]}"; do
      if [ "$s" = "$item" ]; then
        found=1
        break
      fi
    done
    if [ "$found" = 0 ]; then
      printf 'install.sh: unknown skill %q\n' "$item" >&2
      exit 2
    fi
    SELECTED_SKILLS+=("$item")
  done
}

array_contains() {
  local needle="$1"; shift
  local item
  for item in "$@"; do
    [ "$item" = "$needle" ] && return 0
  done
  return 1
}

# ---------------------------------------------------------------- Uninstall mode

run_uninstall() {
  tui_init '["Remove symlinks","Remove rules & blocks","Remove hooks & doctor"]'

  if [ -n "$AGENT_ARG" ]; then
    parse_agent_list "$AGENT_ARG"
  else
    SELECTED_AGENTS=("gemini" "claude" "codex")
  fi

  # Step 0: Remove per-skill and subagent symlinks owned by agent-skills
  tui_step 0 "Remove symlinks"
  local agent dir entry removed=0

  for agent in "${SELECTED_AGENTS[@]}"; do
    case "$agent" in
      gemini)
        tui_task_start "Unlinking Gemini skills & subagents"
        removed=0
        for dir in "$HOME/.gemini/config/skills" "$HOME/.gemini/config/agents"; do
          [ -d "$dir" ] && [ ! -L "$dir" ] || continue
          for entry in "$dir"/*; do
            [ -L "$entry" ] || continue
            if is_owned_link "$entry" "$REPO_DIR/skills" || is_owned_link "$entry" "$REPO_DIR/agents"; then
              rm "$entry"
              removed=$((removed + 1))
            fi
          done
        done
        tui_task_done "Unlinking Gemini skills & subagents" "$removed removed"
        ;;
      claude)
        tui_task_start "Unlinking Claude skills & subagents"
        removed=0
        for dir in "$HOME/.claude/skills" "$HOME/.claude/agents"; do
          [ -d "$dir" ] && [ ! -L "$dir" ] || continue
          for entry in "$dir"/*; do
            [ -L "$entry" ] || continue
            if is_owned_link "$entry" "$REPO_DIR/skills" || is_owned_link "$entry" "$REPO_DIR/agents"; then
              rm "$entry"
              removed=$((removed + 1))
            fi
          done
        done
        tui_task_done "Unlinking Claude skills & subagents" "$removed removed"
        ;;
      codex)
        tui_task_start "Unlinking Codex skills"
        removed=0
        dir="$HOME/.agents/skills"
        if [ -d "$dir" ] && [ ! -L "$dir" ]; then
          for entry in "$dir"/*; do
            [ -L "$entry" ] || continue
            if is_owned_link "$entry" "$REPO_DIR/skills"; then
              rm "$entry"
              removed=$((removed + 1))
            fi
          done
        fi
        tui_task_done "Unlinking Codex skills" "$removed removed"
        ;;
    esac
  done

  # Step 1: Remove rules symlink and marked blocks
  tui_step 1 "Remove rules & blocks"
  for agent in "${SELECTED_AGENTS[@]}"; do
    case "$agent" in
      gemini)
        tui_task_start "Removing Gemini rule & GEMINI.md block"
        if is_owned_link "$HOME/.gemini/config/rules/definition-of-done.md" "$REPO_DIR/rules"; then
          rm "$HOME/.gemini/config/rules/definition-of-done.md"
        fi
        python3 -B "$CONFIG_MERGE" md-block-remove --target "$HOME/.gemini/GEMINI.md" --id agent-skills
        tui_task_done "Removing Gemini rule & GEMINI.md block"
        ;;
      claude)
        tui_task_start "Removing CLAUDE.md block"
        python3 -B "$CONFIG_MERGE" md-block-remove --target "$HOME/.claude/CLAUDE.md" --id agent-skills
        tui_task_done "Removing CLAUDE.md block"
        ;;
      codex)
        tui_task_start "Removing Codex AGENTS.md block"
        python3 -B "$CONFIG_MERGE" md-block-remove --target "$HOME/.codex/AGENTS.md" --id agent-skills
        tui_task_done "Removing Codex AGENTS.md block"
        ;;
    esac
  done

  # Step 2: Remove impeccable hooks & doctor.d registration
  tui_step 2 "Remove hooks & doctor"
  for agent in "${SELECTED_AGENTS[@]}"; do
    case "$agent" in
      gemini)
        tui_task_start "Removing Gemini impeccable hook"
        python3 -B "$CONFIG_MERGE" json-remove --target "$HOME/.gemini/config/hooks.json" --key impeccable
        tui_task_done "Removing Gemini impeccable hook"
        ;;
      claude)
        tui_task_start "Removing Claude impeccable hooks"
        python3 -B "$CONFIG_MERGE" claude-hooks-remove --target "$HOME/.claude/settings.json" --match "skills/impeccable/scripts/impeccable"
        tui_task_done "Removing Claude impeccable hooks"
        ;;
    esac
  done

  tui_task_start "Removing dotfiles doctor.d hook"
  local doctor_link="$XDG_CONFIG/dotfiles/doctor.d/agent-skills"
  if is_owned_link "$doctor_link" "$REPO_DIR/bin"; then
    rm "$doctor_link"
    tui_task_done "Removing dotfiles doctor.d hook" "removed"
  else
    tui_task_skip "Removing dotfiles doctor.d hook" "not registered"
  fi

  tui_finish 1 "agent-skills uninstalled cleanly (other toolkits preserved)"
}

# ---------------------------------------------------------------- Install mode

run_install() {
  tui_init '["Select agents","Select skills","Link skills & subagents","Rules & instructions","Hooks & doctor"]'

  discover_all_skills

  # Step 0: Detect & select target agents
  tui_step 0 "Select agents"
  tui_task_start "Detecting installed AI agents"
  detect_installed_agents

  if [ -n "$AGENT_ARG" ]; then
    parse_agent_list "$AGENT_ARG"
    tui_task_done "Detecting installed AI agents" "explicit: ${SELECTED_AGENTS[*]}"
  elif [ "$TUI_MODE" = 1 ] && [ "$NONINTERACTIVE_FLAG" = 0 ]; then
    local req_payload reply
    req_payload="$(python3 -B -c '
import json, sys
detected = set(sys.argv[1:])
if not detected:
    detected = {"gemini", "claude", "codex"}
items = [
    {"id": "gemini", "label": "Antigravity / Gemini", "description": "~/.gemini/config/{skills,agents,rules,hooks.json} + GEMINI.md", "category": "AI Agents", "selected": "gemini" in detected},
    {"id": "claude", "label": "Claude Code",          "description": "~/.claude/{skills,agents,settings.json} + CLAUDE.md",           "category": "AI Agents", "selected": "claude" in detected},
    {"id": "codex",  "label": "Codex",                "description": "~/.agents/skills + ~/.codex/AGENTS.md",                          "category": "AI Agents", "selected": "codex" in detected},
]
print(json.dumps({
    "type": "request_checklist",
    "id": "select-agents",
    "title": "Select Target AI Agents",
    "subtitle": "Detected agents are pre-selected. Space toggles, Enter confirms.",
    "confirm_label": "continue",
    "items": items,
}))
' "${DETECTED_AGENTS[@]+"${DETECTED_AGENTS[@]}"}")"
    emit "$req_payload"
    reply="$(tui_reply)" || { tui_finish 0 "Cancelled"; exit 1; }
    local parsed_agents
    parsed_agents="$(python3 -B -c '
import json, sys
d = json.loads(sys.stdin.read())
if d.get("cancelled"):
    sys.exit(2)
vals = d.get("selected", d.get("values", []))
print(",".join(str(v) for v in vals))
' <<<"$reply")" || { tui_finish 0 "Cancelled by user"; exit 0; }
    parse_agent_list "$parsed_agents"
    tui_task_done "Detecting installed AI agents" "${SELECTED_AGENTS[*]:-none}"
  else
    if [ "${#DETECTED_AGENTS[@]}" -gt 0 ]; then
      SELECTED_AGENTS=("${DETECTED_AGENTS[@]}")
      tui_task_done "Detecting installed AI agents" "detected: ${SELECTED_AGENTS[*]}"
    else
      SELECTED_AGENTS=("gemini" "claude" "codex")
      tui_task_warn "Detecting installed AI agents" "none detected; defaulting to gemini claude codex"
    fi
  fi

  if [ "${#SELECTED_AGENTS[@]}" -eq 0 ]; then
    tui_finish 1 "No agents selected; nothing to install"
    return 0
  fi

  # Step 1: Select skills
  tui_step 1 "Select skills"
  tui_task_start "Discovering portable skills"
  if [ -n "$SKILLS_ARG" ]; then
    parse_skill_list "$SKILLS_ARG"
    tui_task_done "Discovering portable skills" "${#SELECTED_SKILLS[@]}/${#ALL_SKILLS[@]} selected"
  elif [ "$TUI_MODE" = 1 ] && [ "$NONINTERACTIVE_FLAG" = 0 ]; then
    local skills_req reply parsed_skills
    skills_req="$(python3 -B -c '
import json, sys
skills = sys.argv[1:]
items = [
    {
        "id": s,
        "label": s,
        "category": "Three.js Game Dev" if s.startswith("threejs-") else "General & Design",
        "selected": True,
    }
    for s in skills
]
print(json.dumps({
    "type": "request_checklist",
    "id": "select-skills",
    "title": f"Select Portable Skills ({len(skills)} available)",
    "subtitle": "All skills are pre-selected. Space toggles, Enter confirms.",
    "confirm_label": "install",
    "items": items,
}))
' "${ALL_SKILLS[@]}")"
    emit "$skills_req"
    reply="$(tui_reply)" || { tui_finish 0 "Cancelled"; exit 1; }
    parsed_skills="$(python3 -B -c '
import json, sys
d = json.loads(sys.stdin.read())
if d.get("cancelled"):
    sys.exit(2)
vals = d.get("selected", d.get("values", []))
print(",".join(str(v) for v in vals))
' <<<"$reply")" || { tui_finish 0 "Cancelled by user"; exit 0; }
    if [ -z "$parsed_skills" ]; then
      SELECTED_SKILLS=()
    else
      parse_skill_list "$parsed_skills"
    fi
    tui_task_done "Discovering portable skills" "${#SELECTED_SKILLS[@]}/${#ALL_SKILLS[@]} selected"
  else
    SELECTED_SKILLS=("${ALL_SKILLS[@]}")
    tui_task_done "Discovering portable skills" "${#SELECTED_SKILLS[@]} skills"
  fi

  # Step 2: Link per-skill symlinks & subagents
  tui_step 2 "Link skills & subagents"
  local agent skill f name

  for agent in "${SELECTED_AGENTS[@]}"; do
    case "$agent" in
      gemini)
        tui_task_start "Linking Gemini skills (~/.gemini/config/skills)"
        ensure_real_dir "$HOME/.gemini/config/skills" "$REPO_DIR/skills"
        for skill in "${SELECTED_SKILLS[@]+"${SELECTED_SKILLS[@]}"}"; do
          tui_detail "skills/$skill"
          safe_link "$REPO_DIR/skills/$skill" "$HOME/.gemini/config/skills/$skill"
        done
        tui_task_done "Linking Gemini skills (~/.gemini/config/skills)" "${#SELECTED_SKILLS[@]} linked"

        tui_task_start "Linking Gemini subagents (~/.gemini/config/agents)"
        ensure_real_dir "$HOME/.gemini/config/agents" "$REPO_DIR/agents"
        local ag_count=0
        for f in "$REPO_DIR"/agents/*.md; do
          [ -f "$f" ] || continue
          name="$(basename "$f")"
          safe_link "$f" "$HOME/.gemini/config/agents/$name"
          ag_count=$((ag_count + 1))
        done
        tui_task_done "Linking Gemini subagents (~/.gemini/config/agents)" "$ag_count linked"
        ;;
      claude)
        tui_task_start "Linking Claude skills (~/.claude/skills)"
        ensure_real_dir "$HOME/.claude/skills" "$REPO_DIR/skills"
        for skill in "${SELECTED_SKILLS[@]+"${SELECTED_SKILLS[@]}"}"; do
          tui_detail "skills/$skill"
          safe_link "$REPO_DIR/skills/$skill" "$HOME/.claude/skills/$skill"
        done
        tui_task_done "Linking Claude skills (~/.claude/skills)" "${#SELECTED_SKILLS[@]} linked"

        tui_task_start "Linking Claude subagents (~/.claude/agents)"
        ensure_real_dir "$HOME/.claude/agents" "$REPO_DIR/agents"
        local cl_ag_count=0
        for f in "$REPO_DIR"/agents/*.md; do
          [ -f "$f" ] || continue
          name="$(basename "$f")"
          safe_link "$f" "$HOME/.claude/agents/$name"
          cl_ag_count=$((cl_ag_count + 1))
        done
        tui_task_done "Linking Claude subagents (~/.claude/agents)" "$cl_ag_count linked"
        ;;
      codex)
        tui_task_start "Linking Codex skills (~/.agents/skills)"
        ensure_real_dir "$HOME/.agents/skills" "$REPO_DIR/skills"
        for skill in "${SELECTED_SKILLS[@]+"${SELECTED_SKILLS[@]}"}"; do
          tui_detail "skills/$skill"
          safe_link "$REPO_DIR/skills/$skill" "$HOME/.agents/skills/$skill"
        done
        tui_task_done "Linking Codex skills (~/.agents/skills)" "${#SELECTED_SKILLS[@]} linked"
        ;;
    esac
  done

  # Step 3: Rules & marked blocks
  tui_step 3 "Rules & instructions"
  for agent in "${SELECTED_AGENTS[@]}"; do
    case "$agent" in
      gemini)
        tui_task_start "Linking Gemini global rule & updating GEMINI.md"
        ensure_real_dir "$HOME/.gemini/config/rules" "$REPO_DIR/rules"
        safe_link "$REPO_DIR/rules/definition-of-done.md" "$HOME/.gemini/config/rules/definition-of-done.md"
        python3 -B "$CONFIG_MERGE" md-block-upsert \
          --target "$HOME/.gemini/GEMINI.md" \
          --id agent-skills \
          --content-file "$REPO_DIR/rules/gemini-defaults.md"
        tui_task_done "Linking Gemini global rule & updating GEMINI.md"
        ;;
      claude)
        tui_task_start "Updating ~/.claude/CLAUDE.md marked block"
        python3 -B "$CONFIG_MERGE" md-block-upsert \
          --target "$HOME/.claude/CLAUDE.md" \
          --id agent-skills \
          --content-file "$REPO_DIR/rules/definition-of-done.md" \
          --strip-frontmatter
        tui_task_done "Updating ~/.claude/CLAUDE.md marked block"
        ;;
      codex)
        tui_task_start "Updating ~/.codex/AGENTS.md marked block"
        python3 -B "$CONFIG_MERGE" md-block-upsert \
          --target "$HOME/.codex/AGENTS.md" \
          --id agent-skills \
          --content-file "$REPO_DIR/rules/definition-of-done.md" \
          --strip-frontmatter
        tui_task_done "Updating ~/.codex/AGENTS.md marked block"
        ;;
    esac
  done

  # Step 4: Hooks & doctor registration
  tui_step 4 "Hooks & doctor"
  local has_impeccable=0
  if [ "${#SELECTED_SKILLS[@]}" -gt 0 ] && array_contains "impeccable" "${SELECTED_SKILLS[@]}"; then
    has_impeccable=1
  fi

  for agent in "${SELECTED_AGENTS[@]}"; do
    case "$agent" in
      gemini)
        if [ "$has_impeccable" = 1 ]; then
          tui_task_start "Merging Gemini impeccable hook (~/.gemini/config/hooks.json)"
          python3 -B "$CONFIG_MERGE" json-upsert \
            --target "$HOME/.gemini/config/hooks.json" \
            --source "$REPO_DIR/hooks/gemini-impeccable.json" \
            --key impeccable
          tui_task_done "Merging Gemini impeccable hook (~/.gemini/config/hooks.json)"
        else
          tui_task_skip "Merging Gemini impeccable hook" "impeccable not selected"
        fi
        ;;
      claude)
        if [ "$has_impeccable" = 1 ]; then
          tui_task_start "Merging Claude impeccable hooks (~/.claude/settings.json)"
          python3 -B "$CONFIG_MERGE" claude-hooks-upsert \
            --target "$HOME/.claude/settings.json" \
            --source "$REPO_DIR/hooks/claude-impeccable.json" \
            --match "skills/impeccable/scripts/impeccable"
          tui_task_done "Merging Claude impeccable hooks (~/.claude/settings.json)"
        else
          tui_task_skip "Merging Claude impeccable hooks" "impeccable not selected"
        fi
        ;;
    esac
  done

  tui_task_start "Registering dotfiles doctor.d check"
  mkdir -p "$XDG_CONFIG/dotfiles/doctor.d"
  safe_link "$DOCTOR_BIN" "$XDG_CONFIG/dotfiles/doctor.d/agent-skills"
  tui_task_done "Registering dotfiles doctor.d check" "~/.config/dotfiles/doctor.d/agent-skills"

  # Highlighted manual actions
  local login_steps=()
  if array_contains "gemini" "${SELECTED_AGENTS[@]}"; then
    login_steps+=("Antigravity / Gemini: sign in via Antigravity app or run 'agy auth login'")
  fi
  if array_contains "claude" "${SELECTED_AGENTS[@]}"; then
    login_steps+=("Claude Code: run 'claude' and complete account sign-in if not authenticated")
  fi
  if array_contains "codex" "${SELECTED_AGENTS[@]}"; then
    login_steps+=("Codex: run 'codex login' if not already authenticated")
  fi
  add_manual_action \
    "Verify AI agent CLI logins" \
    "$REPO_DIR/bin/agent-skills-doctor" \
    "${login_steps[@]}"

  add_manual_action \
    "Restart active AI agent sessions" \
    "dots-doctor" \
    "Restart open Antigravity, Claude Code, and Codex sessions to reload skills, subagents, rules, and hooks"

  tui_finish 1 "agent-skills installed for ${SELECTED_AGENTS[*]} (${#SELECTED_SKILLS[@]} skills)"
}

if [ "$UNINSTALL_FLAG" = 1 ]; then
  run_uninstall
else
  run_install
fi
