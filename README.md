# agent-skills

Portable AI agent skills (`SKILL.md`), global Definition of Done rules, subagents, and UI quality hooks with a non-destructive multi-agent installer for **Antigravity / Gemini**, **Claude Code**, and **Codex**.

## What's Included

- **`skills/` (27 portable skills):** `asset-gen` (Godogen), `break-ui` (Emil Kowalski), `deep-debug`, `deep-research`, `emil-design-eng` (Emil Kowalski), `engine-guide` (Godogen), `enhance-prompt`, `fix-layout-shift` (Emil Kowalski), `gemini-frontend-design`, `gestures` (Emil Kowalski), `impeccable`, `learn-taste` (Emil Kowalski), `mobile-native` (Emil Kowalski), `pixelcore`, `pixelfx`, `repo-agents-init`, `review`, `rex`, `stitch-extract-design-md`, `swarm-playbook`, and 7 `threejs-*` game development skills.
- **`agents/` (3 portable subagents):** `codebase-mapper.md`, `investigator.md`, `verifier.md`.
- **`rules/`:** `definition-of-done.md` (4-step diff review, selective Claude routing, quota fallback, scannable formatting) and `gemini-defaults.md`.
- **`hooks/`:** `impeccable` UI-check hook definitions for Antigravity/Gemini (`gemini-impeccable.json`) and Claude Code (`claude-impeccable.json`).
- **Auto-bonding:** Registers `~/.config/dotfiles/doctor.d/agent-skills` so `dots-doctor` (from `dotfiles`) checks your agent setup automatically.

## Quick Start

```bash
git clone https://github.com/gmarques-x/agent-skills.git ~/Developer/agent-skills
cd ~/Developer/agent-skills
./install.sh
```

### Installer Options

```bash
./install.sh                                  # Interactive Zen TUI (auto-detects installed agents)
./install.sh --agent all --non-interactive    # Wire Gemini, Claude, and Codex without prompts
./install.sh --agent gemini,claude --plain    # Plain CLI output for specific agents
./install.sh --skills review,deep-debug       # Install a specific subset of skills
./install.sh --uninstall                      # Remove ONLY agent-skills symlinks, blocks, and hooks
./install.sh --demo                           # Preview the Zen TUI without touching your system
```

## Non-Destructive Coexistence

`agent-skills` is designed to coexist safely with sibling toolkits (such as `second-brain`) and your own custom skills:

- **Per-skill symlinks only:** Never symlinks parent `skills/` or `agents/` directories. If a legacy directory symlink is found, it is safely migrated to a real directory while preserving existing entries.
- **Marked Markdown blocks:** Global instructions are managed inside `<!-- BEGIN:agent-skills --> ... <!-- END:agent-skills -->` blocks in `~/.gemini/GEMINI.md`, `~/.claude/CLAUDE.md`, and `~/.codex/AGENTS.md`. Legacy whole-file symlinks are converted cleanly to regular files first so sibling repos are never mutated.
- **Non-destructive JSON merging:** `impeccable` hooks are merged into `~/.gemini/config/hooks.json` and `~/.claude/settings.json` without touching other hook groups (e.g. `second-brain-auto`, `rex`) or user settings.
- **Clean `--uninstall`:** Removes only symlinks pointing into this repository, the `agent-skills` marked blocks, and the `impeccable` hook entries.

## Health Check & Tests

```bash
# Run read-only health check
./bin/agent-skills-doctor

# Run automated sandboxed test suite (uses a temp $HOME; never touches live configs)
bash tests/install.test.sh
```
