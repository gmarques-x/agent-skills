# agent-skills

Lean, non-destructive multi-agent skill installer for **Antigravity / Gemini**, **Claude Code**, and **Codex**.

Bundles the official [Google Gemini Demolab](https://github.com/google-gemini/demolab) skills alongside two lightweight, non-overlapping workflow and UI QA skills—**skills only** (never touches `GEMINI.md`, `CLAUDE.md`, `AGENTS.md`, `hooks.json`, or `settings.json`).

## Included Skills (5)

| Skill | Source | License | Purpose |
| :--- | :--- | :--- | :--- |
| `deep-research` | [google-gemini/demolab](https://github.com/google-gemini/demolab) | Apache-2.0 | Parallel multi-agent research and cited report synthesis |
| `gemini-frontend-design` | [google-gemini/demolab](https://github.com/google-gemini/demolab) | Apache-2.0 | Visual direction, typography, color, imagery, and motion for web UIs |
| `nano-banana-parallax` | [google-gemini/demolab](https://github.com/google-gemini/demolab) | Apache-2.0 | Scroll-driven 4K multi-plane 2.5D parallax storytelling sites + contrast QA |
| `repo-agents-init` | Local | MIT | Scaffolds compact, swarm-ready root `AGENTS.md` files |
| `break-ui` | [emilkowalski/skills](https://github.com/emilkowalski/skills) | MIT | Adversarial UI stress-testing checklist for edge cases and overflow |

See [THIRD_PARTY_NOTICES.md](./THIRD_PARTY_NOTICES.md) and each skill's `LICENSE` file for full attribution.

## Quick Start

```bash
git clone https://github.com/gmarques-x/agent-skills.git ~/Developer/agent-skills
cd ~/Developer/agent-skills
./install.sh
```

### Installer Options

```bash
./install.sh                                          # Interactive Zen TUI (auto-detects installed agents)
./install.sh --agent all --non-interactive            # Link into Gemini, Claude, and Codex without prompts
./install.sh --agent gemini,claude --plain            # Plain CLI output for specific agents
./install.sh --skills deep-research,repo-agents-init  # Install a specific subset of skills
./install.sh --uninstall                              # Remove ONLY symlinks & doctor hook owned by agent-skills
./install.sh --demo                                   # Preview the Zen TUI without touching your system
```

## Install Targets & Non-Destructive Coexistence

`install.sh` creates **per-skill symlinks only** and never mutates your global rules, hooks, or sibling toolkits:

- **Antigravity / Gemini:** `~/.gemini/config/skills/<skill>`
- **Claude Code:** `~/.claude/skills/<skill>`
- **Codex:** `~/.agents/skills/<skill>`
- **Dotfiles health check:** `~/.config/dotfiles/doctor.d/agent-skills` -> `bin/agent-skills-doctor`

If a legacy whole-directory symlink is found at a target `skills/` path (absolute or relative), it is safely converted to a real directory while preserving existing sibling entries. Any colliding non-owned file or symlink is backed up under `${XDG_STATE_HOME:-~/.local/state}/agent-skills/backup/`.

## Updating Google Demolab Skills

```bash
# Preview upstream sync without modifying files
./bin/sync-demolab --dry-run

# Pull latest Google Gemini demolab skills and inspect diff before committing
./bin/sync-demolab
git diff
```

## Health Check & Tests

```bash
# Run read-only health check
./bin/agent-skills-doctor

# Run automated sandboxed test suite (uses a temp $HOME; never touches live configs)
bash tests/install.test.sh
```
