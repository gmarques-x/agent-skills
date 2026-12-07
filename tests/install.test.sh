#!/usr/bin/env bash
# Sandboxed test suite for agent-skills installer, config-merge.py, and agent-skills-doctor.
# Never touches live ~/.gemini, ~/.claude, ~/.codex, or ~/.config.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALL="$REPO_DIR/install.sh"
DOCTOR="$REPO_DIR/bin/agent-skills-doctor"

PASS=0
FAIL=0
TMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/agent-skills-test.XXXXXX")"
trap 'rm -rf "$TMP_ROOT"' EXIT

pass() { PASS=$((PASS + 1)); printf '  ✓ %s\n' "$1"; }
fail() { FAIL=$((FAIL + 1)); printf '  ✗ %s\n' "$1" >&2; }

assert_true() {
  local desc="$1"; shift
  if "$@"; then pass "$desc"; else fail "$desc"; fi
}

assert_false() {
  local desc="$1"; shift
  if "$@"; then fail "$desc"; else pass "$desc"; fi
}

assert_eq() {
  local desc="$1" got="$2" want="$3"
  if [ "$got" = "$want" ]; then
    pass "$desc"
  else
    fail "$desc (got='$got', want='$want')"
  fi
}

echo "=== 1. Clean install (--agent all --non-interactive) ==="
H1="$TMP_ROOT/home1"
mkdir -p "$H1"
OUT1="$(HOME="$H1" XDG_CONFIG_HOME="$H1/.config" XDG_STATE_HOME="$H1/.local/state" \
  bash "$INSTALL" --non-interactive --agent all)"

assert_true "Plain output includes MANUAL STEPS REMAINING" grep -q "MANUAL STEPS REMAINING" <<<"$OUT1"
assert_false "~/.gemini/config/skills is a real dir (not symlink)" test -L "$H1/.gemini/config/skills"
assert_false "~/.claude/skills is a real dir (not symlink)" test -L "$H1/.claude/skills"
assert_false "~/.agents/skills is a real dir (not symlink)" test -L "$H1/.agents/skills"
assert_false "~/.gemini/config/agents is a real dir (not symlink)" test -L "$H1/.gemini/config/agents"
assert_false "~/.claude/agents is a real dir (not symlink)" test -L "$H1/.claude/agents"

SKILL_COUNT="$(find "$REPO_DIR/skills" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')"
assert_eq "Repository contains 27 portable skills" "$SKILL_COUNT" "27"
assert_false "adr is NOT in agent-skills" test -e "$REPO_DIR/skills/adr"
assert_false "wrap is NOT in agent-skills" test -e "$REPO_DIR/skills/wrap"
assert_true "rex skill is present in agent-skills" test -f "$REPO_DIR/skills/rex/SKILL.md"
assert_true "engine-guide skill (godogen) is present in agent-skills" test -f "$REPO_DIR/skills/engine-guide/SKILL.md"
assert_true "asset-gen skill (godogen) is present in agent-skills" test -f "$REPO_DIR/skills/asset-gen/SKILL.md"
for emil_skill in emil-design-eng mobile-native gestures break-ui fix-layout-shift learn-taste; do
  assert_true "$emil_skill skill (emilkowalski) is present in agent-skills" test -f "$REPO_DIR/skills/$emil_skill/SKILL.md"
done

for dir in "$H1/.gemini/config/skills" "$H1/.claude/skills" "$H1/.agents/skills"; do
  cnt="$(find "$dir" -mindepth 1 -maxdepth 1 -type l | wc -l | tr -d ' ')"
  assert_eq "27 per-skill symlinks in ${dir#"$H1"/}" "$cnt" "27"
  assert_true "rex symlink resolves in ${dir#"$H1"/}" test -f "$dir/rex/SKILL.md"
  assert_true "impeccable symlink resolves in ${dir#"$H1"/}" test -f "$dir/impeccable/SKILL.md"
  assert_true "emil-design-eng symlink resolves in ${dir#"$H1"/}" test -f "$dir/emil-design-eng/SKILL.md"
done

for ag in codebase-mapper.md investigator.md verifier.md; do
  assert_true "Gemini subagent $ag linked" test -L "$H1/.gemini/config/agents/$ag"
  assert_true "Claude subagent $ag linked" test -L "$H1/.claude/agents/$ag"
done

assert_true "Gemini definition-of-done rule linked" test -L "$H1/.gemini/config/rules/definition-of-done.md"
assert_true "GEMINI.md has agent-skills marked block" grep -q "<!-- BEGIN:agent-skills -->" "$H1/.gemini/GEMINI.md"
assert_true "CLAUDE.md has agent-skills marked block" grep -q "<!-- BEGIN:agent-skills -->" "$H1/.claude/CLAUDE.md"
assert_false "CLAUDE.md stripped YAML frontmatter" grep -q "^trigger: always_on" "$H1/.claude/CLAUDE.md"
assert_true "Codex AGENTS.md has agent-skills marked block" grep -q "<!-- BEGIN:agent-skills -->" "$H1/.codex/AGENTS.md"
assert_true "doctor.d/agent-skills symlink registered" test -L "$H1/.config/dotfiles/doctor.d/agent-skills"
assert_true "agent-skills-doctor passes on clean install" bash -c 'HOME="$1" XDG_CONFIG_HOME="$1/.config" bash "$2" >/dev/null' _ "$H1" "$DOCTOR"

echo "=== 2. Idempotency check ==="
HOME="$H1" XDG_CONFIG_HOME="$H1/.config" XDG_STATE_HOME="$H1/.local/state" \
  bash "$INSTALL" --non-interactive --agent all >/dev/null

GEMINI_BLOCKS="$(grep -c "<!-- BEGIN:agent-skills -->" "$H1/.gemini/GEMINI.md")"
CLAUDE_BLOCKS="$(grep -c "<!-- BEGIN:agent-skills -->" "$H1/.claude/CLAUDE.md")"
CODEX_BLOCKS="$(grep -c "<!-- BEGIN:agent-skills -->" "$H1/.codex/AGENTS.md")"
assert_eq "GEMINI.md still has exactly 1 block after re-run" "$GEMINI_BLOCKS" "1"
assert_eq "CLAUDE.md still has exactly 1 block after re-run" "$CLAUDE_BLOCKS" "1"
assert_eq "AGENTS.md still has exactly 1 block after re-run" "$CODEX_BLOCKS" "1"

CLAUDE_STOP_COUNT="$(python3 -B -c 'import json,sys; d=json.load(open(sys.argv[1])); print(len(d["hooks"]["Stop"]))' "$H1/.claude/settings.json")"
assert_eq "Claude settings.json has no duplicate Stop hooks after re-run" "$CLAUDE_STOP_COUNT" "1"

echo "=== 3. Coexistence with second-brain & --uninstall ==="
H2="$TMP_ROOT/home2"
FAKE_SB="$TMP_ROOT/fake-second-brain"
mkdir -p "$FAKE_SB/skills/adr" "$FAKE_SB/skills/wrap" "$FAKE_SB/rules"
printf '# adr\n' >"$FAKE_SB/skills/adr/SKILL.md"
printf '# wrap\n' >"$FAKE_SB/skills/wrap/SKILL.md"
printf '# second-brain rule\n' >"$FAKE_SB/rules/second-brain.md"

mkdir -p "$H2/.gemini/config/skills" "$H2/.gemini/config/rules" \
         "$H2/.claude/skills" "$H2/.agents/skills" "$H2/.codex"
ln -s "$FAKE_SB/skills/adr" "$H2/.gemini/config/skills/adr"
ln -s "$FAKE_SB/skills/wrap" "$H2/.gemini/config/skills/wrap"
ln -s "$FAKE_SB/rules/second-brain.md" "$H2/.gemini/config/rules/second-brain.md"
ln -s "$FAKE_SB/skills/adr" "$H2/.claude/skills/adr"
ln -s "$FAKE_SB/skills/wrap" "$H2/.claude/skills/wrap"
ln -s "$FAKE_SB/skills/adr" "$H2/.agents/skills/adr"
ln -s "$FAKE_SB/skills/wrap" "$H2/.agents/skills/wrap"

cat >"$H2/.gemini/config/hooks.json" <<'EOF'
{
  "second-brain-auto": {
    "SessionStart": [{"type": "command", "command": "python3 -B ~/.local/bin/second-brain-sync --hook", "timeout": 10}]
  }
}
EOF

cat >"$H2/.claude/settings.json" <<'EOF'
{
  "theme": "everforest",
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          {"type": "command", "command": "[ ! -f '/Users/olduser/.claude/skills/impeccable/scripts/impeccable' ] || '/Users/olduser/.claude/skills/impeccable/scripts/impeccable' hook", "timeout": 5}
        ]
      },
      {
        "hooks": [
          {"type": "command", "command": "rex __internal session-start --agent claude", "timeout": 5}
        ]
      }
    ]
  }
}
EOF

for f in "$H2/.gemini/GEMINI.md" "$H2/.claude/CLAUDE.md" "$H2/.codex/AGENTS.md"; do
  cat >"$f" <<'EOF'
# Custom User Header

<!-- BEGIN:second-brain -->
Second Brain instructions here.
<!-- END:second-brain -->
EOF
done

HOME="$H2" XDG_CONFIG_HOME="$H2/.config" XDG_STATE_HOME="$H2/.local/state" \
  bash "$INSTALL" --non-interactive --agent all >/dev/null

assert_true "second-brain adr preserved in Gemini" test -L "$H2/.gemini/config/skills/adr"
assert_true "second-brain wrap preserved in Claude" test -L "$H2/.claude/skills/wrap"
assert_true "second-brain adr preserved in Codex" test -L "$H2/.agents/skills/adr"
assert_true "second-brain.md rule preserved in Gemini" test -L "$H2/.gemini/config/rules/second-brain.md"
assert_true "second-brain-auto hook preserved alongside impeccable" python3 -B -c '
import json, sys
d = json.load(open(sys.argv[1]))
assert "second-brain-auto" in d and "impeccable" in d
' "$H2/.gemini/config/hooks.json"

assert_true "Claude settings.json keeps theme, rex hook, and upgrades legacy impeccable path" python3 -B -c '
import json, sys
d = json.load(open(sys.argv[1]))
assert d.get("theme") == "everforest"
ss = d["hooks"]["SessionStart"]
cmds = [h["command"] for e in ss for h in e.get("hooks", [])]
assert any("rex __internal" in c for c in cmds), f"missing rex: {cmds}"
assert sum(1 for c in cmds if "skills/impeccable/scripts/impeccable" in c) == 1, f"dup impeccable: {cmds}"
assert not any("/Users/olduser/" in c for c in cmds), f"legacy path still present: {cmds}"
' "$H2/.claude/settings.json"

for f in "$H2/.gemini/GEMINI.md" "$H2/.claude/CLAUDE.md" "$H2/.codex/AGENTS.md"; do
  assert_true "Both second-brain & agent-skills blocks exist in $(basename "$f")" \
    bash -c 'grep -q "<!-- BEGIN:second-brain -->" "$1" && grep -q "<!-- BEGIN:agent-skills -->" "$1" && grep -q "Custom User Header" "$1"' _ "$f"
done

# Now uninstall and ensure ONLY agent-skills entries are removed
HOME="$H2" XDG_CONFIG_HOME="$H2/.config" XDG_STATE_HOME="$H2/.local/state" \
  bash "$INSTALL" --uninstall --non-interactive >/dev/null

assert_false "review skill removed from Gemini on uninstall" test -e "$H2/.gemini/config/skills/review"
assert_false "rex skill removed from Claude on uninstall" test -e "$H2/.claude/skills/rex"
assert_false "review skill removed from Codex on uninstall" test -e "$H2/.agents/skills/review"
assert_false "Gemini subagent removed on uninstall" test -e "$H2/.gemini/config/agents/verifier.md"
assert_false "Gemini definition-of-done.md removed on uninstall" test -e "$H2/.gemini/config/rules/definition-of-done.md"
assert_false "doctor.d/agent-skills removed on uninstall" test -e "$H2/.config/dotfiles/doctor.d/agent-skills"

assert_true "second-brain adr SURVIVED uninstall in Gemini" test -L "$H2/.gemini/config/skills/adr"
assert_true "second-brain wrap SURVIVED uninstall in Claude" test -L "$H2/.claude/skills/wrap"
assert_true "second-brain adr SURVIVED uninstall in Codex" test -L "$H2/.agents/skills/adr"
assert_true "second-brain.md rule SURVIVED uninstall" test -L "$H2/.gemini/config/rules/second-brain.md"

assert_true "Gemini hooks.json keeps second-brain-auto & removes impeccable" python3 -B -c '
import json, sys
d = json.load(open(sys.argv[1]))
assert "second-brain-auto" in d and "impeccable" not in d
' "$H2/.gemini/config/hooks.json"

assert_true "Claude settings.json keeps theme + rex & removes impeccable" python3 -B -c '
import json, sys
d = json.load(open(sys.argv[1]))
assert d.get("theme") == "everforest"
ss = d["hooks"]["SessionStart"]
cmds = [h["command"] for e in ss for h in e.get("hooks", [])]
assert any("rex __internal" in c for c in cmds)
assert not any("skills/impeccable/scripts/impeccable" in c for c in cmds)
assert "PostToolUse" not in d["hooks"] and "Stop" not in d["hooks"]
' "$H2/.claude/settings.json"

for f in "$H2/.gemini/GEMINI.md" "$H2/.claude/CLAUDE.md" "$H2/.codex/AGENTS.md"; do
  assert_false "agent-skills block removed from $(basename "$f")" grep -q "<!-- BEGIN:agent-skills -->" "$f"
  assert_true "second-brain block + user header SURVIVED in $(basename "$f")" \
    bash -c 'grep -q "<!-- BEGIN:second-brain -->" "$1" && grep -q "Custom User Header" "$1"' _ "$f"
done

echo "=== 4. Legacy whole-file & parent-dir symlink migration ==="
H3="$TMP_ROOT/home3"
LEGACY_SRC="$TMP_ROOT/legacy-repo"
mkdir -p "$LEGACY_SRC/skills/adr" "$LEGACY_SRC/skills/review"
printf '# legacy adr\n' >"$LEGACY_SRC/skills/adr/SKILL.md"
printf '# legacy review\n' >"$LEGACY_SRC/skills/review/SKILL.md"
printf '# Original Legacy Claude\n' >"$LEGACY_SRC/CLAUDE.md"
printf '{"second-brain-auto":{"Stop":[]}}\n' >"$LEGACY_SRC/hooks.json"

mkdir -p "$H3/.gemini/config" "$H3/.claude"
ln -s "$LEGACY_SRC/skills" "$H3/.gemini/config/skills"
ln -s "$LEGACY_SRC/hooks.json" "$H3/.gemini/config/hooks.json"
ln -s "$LEGACY_SRC/CLAUDE.md" "$H3/.claude/CLAUDE.md"

ORIG_CLAUDE_HASH="$(shasum "$LEGACY_SRC/CLAUDE.md" | awk '{print $1}')"
ORIG_HOOKS_HASH="$(shasum "$LEGACY_SRC/hooks.json" | awk '{print $1}')"

HOME="$H3" XDG_CONFIG_HOME="$H3/.config" XDG_STATE_HOME="$H3/.local/state" \
  bash "$INSTALL" --non-interactive --agent gemini,claude >/dev/null

assert_false "Legacy skills dir symlink converted to real dir" test -L "$H3/.gemini/config/skills"
assert_true "Legacy adr skill preserved after dir migration" test -L "$H3/.gemini/config/skills/adr"
assert_true "agent-skills review linked after dir migration" test "$H3/.gemini/config/skills/review" -ef "$REPO_DIR/skills/review"
assert_false "Legacy CLAUDE.md symlink converted to regular file" test -L "$H3/.claude/CLAUDE.md"
assert_false "Legacy hooks.json symlink converted to regular file" test -L "$H3/.gemini/config/hooks.json"
assert_eq "Original legacy CLAUDE.md target untouched" "$(shasum "$LEGACY_SRC/CLAUDE.md" | awk '{print $1}')" "$ORIG_CLAUDE_HASH"
assert_eq "Original legacy hooks.json target untouched" "$(shasum "$LEGACY_SRC/hooks.json" | awk '{print $1}')" "$ORIG_HOOKS_HASH"
assert_false "Legacy skills target dir was NOT polluted with rex" test -e "$LEGACY_SRC/skills/rex"

echo "=== 5. Selective --agent, --skills, and auto-detection ==="
H4="$TMP_ROOT/home4"
mkdir -p "$H4/.claude"
HOME="$H4" XDG_CONFIG_HOME="$H4/.config" XDG_STATE_HOME="$H4/.local/state" \
  AGENT_SKILLS_DETECT_ONLY_DIRS=1 \
  bash "$INSTALL" --non-interactive --skills review,rex >/dev/null

assert_true "Auto-detected Claude got review" test -L "$H4/.claude/skills/review"
assert_true "Auto-detected Claude got rex" test -L "$H4/.claude/skills/rex"
assert_false "Unselected skill impeccable NOT linked" test -e "$H4/.claude/skills/impeccable"
assert_false "Impeccable hook NOT written when skill unselected" test -e "$H4/.claude/settings.json"
assert_false "Undetected Gemini dir was NOT created" test -d "$H4/.gemini"
assert_false "Undetected Codex dir was NOT created" test -d "$H4/.codex"

echo "=== 6. Public-repo hygiene & zero-leak check ==="
LEAKS="$(python3 -B -c '
import pathlib, re, sys
root = pathlib.Path(sys.argv[1])
patterns = [
    re.compile(r"BEGIN [A-Z ]*PRIVATE KEY"),
    re.compile(r"\b(ghp_|gho_|AIza[0-9A-Za-z_-]{10}|sk-[0-9A-Za-z]{20})"),
    re.compile(r"/Users/[A-Za-z0-9._-]+/"),
    re.compile(r"~/Developer/second-brain"),
]
hits = []
for p in root.rglob("*"):
    if ".git" in p.parts or "__pycache__" in p.parts or p.suffix == ".pyc" or not p.is_file():
        continue
    if p.name == "install.test.sh":
        continue
    try:
        text = p.read_text(encoding="utf-8", errors="ignore")
    except OSError:
        continue
    for idx, line in enumerate(text.splitlines(), 1):
        for pat in patterns:
            if pat.search(line):
                hits.append(f"{p.relative_to(root)}:{idx}: {line.strip()[:80]}")
print("\n".join(hits))
' "$REPO_DIR")"
assert_eq "Zero secrets or personal paths in repo" "$LEAKS" ""

echo "=== 7. Zen TUI worker JSON FD protocol & syntax check ==="
H5="$TMP_ROOT/home5"
mkdir -p "$H5/.gemini"
assert_true "bin/install-tui.py exists and compiles cleanly" python3 -B -c '
import pathlib, sys
for name in ("bin/install-tui.py", "bin/config-merge.py"):
    p = pathlib.Path(sys.argv[1]) / name
    assert p.is_file(), f"missing {p}"
    compile(p.read_text(encoding="utf-8"), str(p), "exec")
' "$REPO_DIR"

assert_true "install.sh --worker speaks valid Zen TUI JSON FD protocol" python3 -B -c '
import json, os, subprocess, sys

repo, home = sys.argv[1], sys.argv[2]
ev_r, ev_w = os.pipe()
rp_r, rp_w = os.pipe()
env = os.environ.copy()
env["HOME"] = home
env["XDG_CONFIG_HOME"] = os.path.join(home, ".config")
env["XDG_STATE_HOME"] = os.path.join(home, ".local", "state")
env["AGENT_SKILLS_DETECT_ONLY_DIRS"] = "1"
env["TUI_EVENT_FD"] = str(ev_w)
env["TUI_REPLY_FD"] = str(rp_r)

proc = subprocess.Popen(
    ["bash", os.path.join(repo, "install.sh"), "--worker"],
    env=env,
    pass_fds=(ev_w, rp_r),
    stdout=subprocess.PIPE,
    stderr=subprocess.PIPE,
)
os.close(ev_w)
os.close(rp_r)

events = []
with os.fdopen(ev_r, "r", encoding="utf-8") as ev_fh, os.fdopen(rp_w, "w", encoding="utf-8") as rp_fh:
    for line in ev_fh:
        line = line.strip()
        if not line:
            continue
        ev = json.loads(line)
        events.append(ev)
        if ev.get("type") == "request_checklist":
            assert all("selected" in item for item in ev["items"]), f"missing selected key: {ev}"
            chosen = ["gemini"] if ev["id"] == "select-agents" else ["review", "rex"]
            rp_fh.write(json.dumps({"id": ev["id"], "cancelled": False, "selected": chosen, "chosen": chosen}) + "\n")
            rp_fh.flush()

rc = proc.wait(timeout=15)
assert rc == 0, f"worker exited {rc}: {proc.stderr.read().decode()}"
types = [e["type"] for e in events]
assert "init" in types, f"missing init: {types}"
assert "request_checklist" in types, f"missing request_checklist: {types}"
assert "manual_action" in types, f"missing manual_action: {types}"
assert "done" in types, f"missing done: {types}"
assert os.path.islink(os.path.join(home, ".gemini/config/skills/review"))
assert os.path.islink(os.path.join(home, ".gemini/config/skills/rex"))
assert not os.path.exists(os.path.join(home, ".gemini/config/skills/impeccable"))
' "$REPO_DIR" "$H5"

echo ""
echo "Summary: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
