#!/usr/bin/env bash
# Sandboxed test suite for agent-skills installer, doctor, and sync-demolab.
# Never touches live ~/.gemini, ~/.claude, ~/.codex, ~/.agents, or ~/.config.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALL="$REPO_DIR/install.sh"
DOCTOR="$REPO_DIR/bin/agent-skills-doctor"
SYNC_SCRIPT="$REPO_DIR/bin/sync-demolab"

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

SKILL_COUNT="$(find "$REPO_DIR/skills" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')"
assert_eq "Repository contains 5 portable skills" "$SKILL_COUNT" "5"
for s in deep-research gemini-frontend-design nano-banana-parallax repo-agents-init break-ui; do
  assert_true "$s SKILL.md present" test -f "$REPO_DIR/skills/$s/SKILL.md"
done

assert_true "Root LICENSE present" test -f "$REPO_DIR/LICENSE"
assert_true "THIRD_PARTY_NOTICES.md present" test -f "$REPO_DIR/THIRD_PARTY_NOTICES.md"
assert_true "deep-research LICENSE present" test -f "$REPO_DIR/skills/deep-research/LICENSE"
assert_true "gemini-frontend-design LICENSE present" test -f "$REPO_DIR/skills/gemini-frontend-design/LICENSE"
assert_true "nano-banana-parallax LICENSE present" test -f "$REPO_DIR/skills/nano-banana-parallax/LICENSE"
assert_true "break-ui LICENSE.md present" test -f "$REPO_DIR/skills/break-ui/LICENSE.md"
assert_false "rules/ directory removed (skills-only)" test -d "$REPO_DIR/rules"
assert_false "agents/ directory removed (skills-only)" test -d "$REPO_DIR/agents"
assert_false "hooks/ directory removed (skills-only)" test -d "$REPO_DIR/hooks"

for dir in "$H1/.gemini/config/skills" "$H1/.claude/skills" "$H1/.agents/skills"; do
  cnt="$(find "$dir" -mindepth 1 -maxdepth 1 -type l | wc -l | tr -d ' ')"
  assert_eq "5 per-skill symlinks in ${dir#"$H1"/}" "$cnt" "5"
  for s in deep-research gemini-frontend-design nano-banana-parallax repo-agents-init break-ui; do
    assert_true "$s symlink resolves in ${dir#"$H1"/}" test -f "$dir/$s/SKILL.md"
  done
done

# Skills-only guarantee: installer must not create instruction/hook/agent files
assert_false "Does not create ~/.gemini/GEMINI.md" test -e "$H1/.gemini/GEMINI.md"
assert_false "Does not create ~/.gemini/config/hooks.json" test -e "$H1/.gemini/config/hooks.json"
assert_false "Does not create ~/.claude/CLAUDE.md" test -e "$H1/.claude/CLAUDE.md"
assert_false "Does not create ~/.claude/settings.json" test -e "$H1/.claude/settings.json"
assert_false "Does not create ~/.codex/AGENTS.md" test -e "$H1/.codex/AGENTS.md"

assert_true "doctor.d/agent-skills symlink registered" test -L "$H1/.config/dotfiles/doctor.d/agent-skills"
assert_true "agent-skills-doctor passes on clean install" bash -c 'HOME="$1" XDG_CONFIG_HOME="$1/.config" bash "$2" >/dev/null' _ "$H1" "$DOCTOR"

echo "=== 2. Idempotency & deduplication ==="
HOME="$H1" XDG_CONFIG_HOME="$H1/.config" XDG_STATE_HOME="$H1/.local/state" \
  bash "$INSTALL" --non-interactive --agent all >/dev/null
cnt="$(find "$H1/.claude/skills" -mindepth 1 -maxdepth 1 -type l | wc -l | tr -d ' ')"
assert_eq "Still 5 symlinks after re-run" "$cnt" "5"

OUT_DUP="$(HOME="$H1" XDG_CONFIG_HOME="$H1/.config" XDG_STATE_HOME="$H1/.local/state" \
  bash "$INSTALL" --non-interactive --agent claude --skills deep-research,deep-research)"
assert_true "Duplicate --skills entries deduplicated to 1/5" grep -q "1/5 selected" <<<"$OUT_DUP"

echo "=== 3. Coexistence, foreign symlink backup & --uninstall ==="
H2="$TMP_ROOT/home2"
FAKE_SB="$TMP_ROOT/fake-second-brain"
FAKE_CUSTOM="$TMP_ROOT/fake-custom"
mkdir -p "$FAKE_SB/skills/adr" "$FAKE_SB/skills/wrap" "$FAKE_CUSTOM/break-ui"
printf '# adr\n' >"$FAKE_SB/skills/adr/SKILL.md"
printf '# wrap\n' >"$FAKE_SB/skills/wrap/SKILL.md"
printf '# custom break-ui\n' >"$FAKE_CUSTOM/break-ui/SKILL.md"

mkdir -p "$H2/.gemini/config/skills" "$H2/.claude/skills" "$H2/.agents/skills" "$H2/.codex"
ln -s "$FAKE_SB/skills/adr" "$H2/.gemini/config/skills/adr"
ln -s "$FAKE_SB/skills/wrap" "$H2/.claude/skills/wrap"
ln -s "$FAKE_SB/skills/adr" "$H2/.agents/skills/adr"
ln -s "$FAKE_CUSTOM/break-ui" "$H2/.claude/skills/break-ui"
printf '# user claude config\n' >"$H2/.claude/CLAUDE.md"
CLAUDE_HASH="$(shasum "$H2/.claude/CLAUDE.md" | awk '{print $1}')"

HOME="$H2" XDG_CONFIG_HOME="$H2/.config" XDG_STATE_HOME="$H2/.local/state" \
  bash "$INSTALL" --non-interactive --agent all >/dev/null

assert_true "second-brain adr preserved in Gemini" test -L "$H2/.gemini/config/skills/adr"
assert_true "second-brain wrap preserved in Claude" test -L "$H2/.claude/skills/wrap"
assert_true "second-brain adr preserved in Codex" test -L "$H2/.agents/skills/adr"
assert_eq "User CLAUDE.md untouched" "$(shasum "$H2/.claude/CLAUDE.md" | awk '{print $1}')" "$CLAUDE_HASH"
assert_true "Foreign colliding symlink break-ui was backed up" bash -c 'find "$1/.local/state/agent-skills/backup" -type l -name break-ui | grep -q .' _ "$H2"
assert_true "Claude break-ui now points to agent-skills" test "$H2/.claude/skills/break-ui" -ef "$REPO_DIR/skills/break-ui"

# Partial uninstall (Claude only) must preserve Gemini links and doctor.d hook
HOME="$H2" XDG_CONFIG_HOME="$H2/.config" XDG_STATE_HOME="$H2/.local/state" \
  bash "$INSTALL" --uninstall --non-interactive --agent claude >/dev/null

assert_false "Claude deep-research removed on partial uninstall" test -e "$H2/.claude/skills/deep-research"
assert_true "Gemini deep-research survived Claude-only uninstall" test -L "$H2/.gemini/config/skills/deep-research"
assert_true "doctor.d/agent-skills preserved while other agents remain linked" test -L "$H2/.config/dotfiles/doctor.d/agent-skills"

# Full uninstall removes remaining owned links and doctor.d hook
HOME="$H2" XDG_CONFIG_HOME="$H2/.config" XDG_STATE_HOME="$H2/.local/state" \
  bash "$INSTALL" --uninstall --non-interactive >/dev/null

assert_false "Gemini deep-research removed on full uninstall" test -e "$H2/.gemini/config/skills/deep-research"
assert_false "Codex repo-agents-init removed on full uninstall" test -e "$H2/.agents/skills/repo-agents-init"
assert_false "doctor.d/agent-skills removed on full uninstall" test -e "$H2/.config/dotfiles/doctor.d/agent-skills"
assert_true "second-brain adr SURVIVED full uninstall in Gemini" test -L "$H2/.gemini/config/skills/adr"
assert_true "second-brain wrap SURVIVED full uninstall in Claude" test -L "$H2/.claude/skills/wrap"
assert_true "second-brain adr SURVIVED full uninstall in Codex" test -L "$H2/.agents/skills/adr"

echo "=== 4. Legacy parent-dir symlink migration (absolute & relative) ==="
H3="$TMP_ROOT/home3"
LEGACY_ABS="$TMP_ROOT/legacy-abs"
mkdir -p "$LEGACY_ABS/skills/adr" "$LEGACY_ABS/skills/deep-research"
printf '# legacy adr\n' >"$LEGACY_ABS/skills/adr/SKILL.md"
printf '# legacy deep-research\n' >"$LEGACY_ABS/skills/deep-research/SKILL.md"

mkdir -p "$H3/legacy-rel/skills/custom-skill"
printf '# custom\n' >"$H3/legacy-rel/skills/custom-skill/SKILL.md"

mkdir -p "$H3/.gemini/config" "$H3/.claude"
ln -s "$LEGACY_ABS/skills" "$H3/.gemini/config/skills"
ln -s "../legacy-rel/skills" "$H3/.claude/skills"

HOME="$H3" XDG_CONFIG_HOME="$H3/.config" XDG_STATE_HOME="$H3/.local/state" \
  bash "$INSTALL" --non-interactive --agent gemini,claude >/dev/null

assert_false "Legacy absolute Gemini skills symlink converted to real dir" test -L "$H3/.gemini/config/skills"
assert_true "Legacy adr skill preserved after absolute migration" test -L "$H3/.gemini/config/skills/adr"
assert_true "agent-skills deep-research linked after migration" test "$H3/.gemini/config/skills/deep-research" -ef "$REPO_DIR/skills/deep-research"
assert_false "Legacy target dir not polluted with break-ui" test -e "$LEGACY_ABS/skills/break-ui"
assert_false "Legacy relative Claude skills symlink converted to real dir" test -L "$H3/.claude/skills"
assert_true "Relative-symlink sibling custom-skill preserved" test -L "$H3/.claude/skills/custom-skill"

echo "=== 5. Selective --skills, auto-detect, glob safety & doctor checks ==="
H4="$TMP_ROOT/home4"
mkdir -p "$H4/.claude"
HOME="$H4" XDG_CONFIG_HOME="$H4/.config" XDG_STATE_HOME="$H4/.local/state" \
  AGENT_SKILLS_DETECT_ONLY_DIRS=1 \
  bash "$INSTALL" --non-interactive --skills deep-research,repo-agents-init >/dev/null

assert_true "Auto-detected Claude got deep-research" test -L "$H4/.claude/skills/deep-research"
assert_true "Auto-detected Claude got repo-agents-init" test -L "$H4/.claude/skills/repo-agents-init"
assert_false "Unselected break-ui NOT linked" test -e "$H4/.claude/skills/break-ui"
assert_false "Undetected Gemini dir NOT created" test -d "$H4/.gemini"
assert_false "Undetected Codex dir NOT created" test -d "$H4/.codex"
assert_true "agent-skills-doctor passes on partial --skills install" \
  bash -c 'HOME="$1" XDG_CONFIG_HOME="$1/.config" bash "$2" >/dev/null' _ "$H4" "$DOCTOR"

# Glob metacharacters in --skills must be rejected, not expanded
assert_false "Glob wildcard in --skills is rejected" \
  bash -c 'HOME="$1" XDG_CONFIG_HOME="$1/.config" XDG_STATE_HOME="$1/.local/state" bash "$2" --non-interactive --agent claude --skills "*" >/dev/null 2>&1' _ "$H4" "$INSTALL"

# Dangling symlink pointing into removed repo skill must make doctor warn & exit 1
ln -s "$REPO_DIR/skills/removed-legacy-skill" "$H4/.claude/skills/removed-legacy-skill"
assert_false "agent-skills-doctor flags dangling repo-owned skill symlink" \
  bash -c 'HOME="$1" XDG_CONFIG_HOME="$1/.config" bash "$2" >/dev/null' _ "$H4" "$DOCTOR"

echo "=== 6. Public-repo hygiene, skill frontmatter & zero-leak check ==="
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

FM_ERRORS="$(python3 -B -c '
import pathlib, re, sys
root = pathlib.Path(sys.argv[1])
errs = []
for p in sorted((root / "skills").glob("*/SKILL.md")):
    txt = p.read_text(encoding="utf-8")
    m = re.match(r"^---\r?\n(.*?)\r?\n---", txt, re.DOTALL)
    if not m:
        errs.append(f"{p}: missing frontmatter")
        continue
    nm = re.search(r"^name:\s*(.+)$", m.group(1), re.M)
    name = nm.group(1).strip().strip("\x27\"") if nm else ""
    if name != p.parent.name:
        errs.append(f"{p}: name {name!r} != dir {p.parent.name!r}")
    if not re.match(r"^[a-z0-9-]+$", name):
        errs.append(f"{p}: invalid skill name {name!r}")
print("\n".join(errs))
' "$REPO_DIR")"
assert_eq "All SKILL.md frontmatter names valid and match directory" "$FM_ERRORS" ""

echo "=== 7. Zen TUI protocol, sync-demolab & syntax check ==="
assert_true "Shell scripts pass bash -n" bash -n "$INSTALL" "$DOCTOR" "$SYNC_SCRIPT" "$REPO_DIR/tests/install.test.sh"
assert_true "bin/install-tui.py compiles cleanly" python3 -B -c '
import pathlib, sys
p = pathlib.Path(sys.argv[1]) / "bin/install-tui.py"
assert p.is_file(), f"missing {p}"
compile(p.read_text(encoding="utf-8"), str(p), "exec")
' "$REPO_DIR"

# Test sync-demolab --dry-run offline against a local mock git repo
MOCK_UP="$TMP_ROOT/mock-demolab"
mkdir -p "$MOCK_UP/skills/deep-research" "$MOCK_UP/skills/gemini-frontend-design" "$MOCK_UP/skills/nano-banana-parallax"
printf 'Apache License\n' >"$MOCK_UP/LICENSE"
printf '# dr\n' >"$MOCK_UP/skills/deep-research/SKILL.md"
printf '# gfd\n' >"$MOCK_UP/skills/gemini-frontend-design/SKILL.md"
printf '# nbp\n' >"$MOCK_UP/skills/nano-banana-parallax/SKILL.md"
git -C "$MOCK_UP" init -q -b main
git -C "$MOCK_UP" config user.email "test@example.com"
git -C "$MOCK_UP" config user.name "Test"
git -C "$MOCK_UP" add .
git -C "$MOCK_UP" commit -q -m "init"

OUT_SYNC="$(bash "$SYNC_SCRIPT" --repo "file://$MOCK_UP" --ref main --dry-run)"
assert_true "bin/sync-demolab --dry-run validates mock upstream repo" grep -q "Dry run complete" <<<"$OUT_SYNC"

H5="$TMP_ROOT/home5"
mkdir -p "$H5/.gemini"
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
            chosen = ["gemini"] if ev["id"] == "select-agents" else ["deep-research", "repo-agents-init"]
            rp_fh.write(json.dumps({"id": ev["id"], "cancelled": False, "selected": chosen, "chosen": chosen}) + "\n")
            rp_fh.flush()

rc = proc.wait(timeout=15)
assert rc == 0, f"worker exited {rc}: {proc.stderr.read().decode()}"
types = [e["type"] for e in events]
assert "init" in types, f"missing init: {types}"
assert "request_checklist" in types, f"missing request_checklist: {types}"
assert "manual_action" in types, f"missing manual_action: {types}"
assert "done" in types, f"missing done: {types}"
assert os.path.islink(os.path.join(home, ".gemini/config/skills/deep-research"))
assert os.path.islink(os.path.join(home, ".gemini/config/skills/repo-agents-init"))
assert not os.path.exists(os.path.join(home, ".gemini/config/skills/break-ui"))
' "$REPO_DIR" "$H5"

echo ""
echo "Summary: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
