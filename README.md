# agent-skills

Lean, non-destructive, **skills-only** multi-agent skill installer for **Antigravity / Gemini**, **Claude Code**, and **Codex**.

Bundles the official [Google Gemini Demolab](https://github.com/google-gemini/demolab) skills alongside lightweight workflow and UI QA skills without ever touching global agent configs (`GEMINI.md`, `CLAUDE.md`, `AGENTS.md`, `hooks.json`, or `settings.json`).

Related: [gmarques-x/dotfiles](https://github.com/gmarques-x/dotfiles) (shares `bin/install-tui.py` Zen TUI and integrates via `~/.config/dotfiles/doctor.d/agent-skills`).

## Included Skills (5)

| Skill | Source | License | Purpose |
| :--- | :--- | :--- | :--- |
| `deep-research` | [google-gemini/demolab](https://github.com/google-gemini/demolab) | Apache-2.0 | Parallel multi-agent research and cited report synthesis |
| `gemini-frontend-design` | [google-gemini/demolab](https://github.com/google-gemini/demolab) | Apache-2.0 | Visual direction, typography, color, imagery, and motion for web UIs |
| `nano-banana-parallax` | [google-gemini/demolab](https://github.com/google-gemini/demolab) | Apache-2.0 | Scroll-driven 4K multi-plane 2.5D parallax storytelling sites + contrast QA |
| `repo-agents-init` | Local | MIT | Scaffolds compact, swarm-ready root `AGENTS.md` files |
| `break-ui` | [emilkowalski/skills](https://github.com/emilkowalski/skills) | MIT | Adversarial UI stress-testing checklist for edge cases and overflow |

See [THIRD_PARTY_NOTICES.md](./THIRD_PARTY_NOTICES.md) and each skill's `LICENSE` / `LICENSE.md` file for full attribution.

## Install Targets & Coexistence Model

```mermaid
flowchart LR
    Repo["~/Developer/agent-skills/skills/name"] --> G["~/.gemini/config/skills/name"]
    Repo --> C["~/.claude/skills/name"]
    Repo --> X["~/.agents/skills/name"]
    Doc["bin/agent-skills-doctor"] --> D["~/.config/dotfiles/doctor.d/agent-skills"]
```

- **Per-skill symlinks only:** Never symlinks the parent `skills/` directory, so sibling toolkits and user-authored skills coexist cleanly:
  - **Antigravity / Gemini:** `~/.gemini/config/skills/<skill>`
  - **Claude Code:** `~/.claude/skills/<skill>`
  - **Codex:** `~/.agents/skills/<skill>`
  - **Dotfiles health check:** `~/.config/dotfiles/doctor.d/agent-skills` → `bin/agent-skills-doctor`
- **Safe migration & backups:** If a legacy whole-directory symlink is found at a target `skills/` path (absolute or relative), it is converted to a real directory while preserving existing sibling entries. Any colliding non-owned file or symlink is backed up under `${XDG_STATE_HOME:-~/.local/state}/agent-skills/backup/<timestamp>/`.
- **Clean `--uninstall`:** Removes only skill symlinks and the doctor hook owned by `agent-skills`.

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

## Updating Google Demolab Skills

```bash
# Preview upstream sync without modifying files
./bin/sync-demolab --dry-run

# Pull latest Google Gemini demolab skills (+ LICENSE) and inspect diff before committing
./bin/sync-demolab
git diff
```

## Repository Layout

- `install.sh` — interactive Zen TUI / plain CLI installer and `--uninstall` entrypoint
- `bin/install-tui.py` — vendored zero-dependency Python 3.9+ stdlib Zen TUI
- `bin/agent-skills-doctor` — read-only health check across `~/.gemini`, `~/.claude`, and `~/.codex`
- `bin/sync-demolab` — upstream sync script for Google Gemini Demolab skills
- `skills/` — 5 portable skills, each self-contained with its own `SKILL.md` and license
- `tests/install.test.sh` — sandboxed temp-`$HOME` test suite
- `THIRD_PARTY_NOTICES.md` — upstream license and attribution notices

## Health Check & Tests

```bash
# Run read-only health check
bash bin/agent-skills-doctor

# Run automated sandboxed test suite (uses a temp $HOME; never touches live configs)
bash tests/install.test.sh

# Syntax-check shell and Python scripts
bash -n install.sh bin/agent-skills-doctor bin/sync-demolab tests/install.test.sh && python3 -m py_compile bin/install-tui.py
```

## Guardrails

- Never symlink parent `skills/` directories—always create per-skill symlinks.
- Never touch global agent config files (`GEMINI.md`, `CLAUDE.md`, `AGENTS.md`, `hooks.json`, `settings.json`).
- Never commit `.env*`, API keys, tokens, private keys, or hardcoded personal paths—this repository is public.
- Retain every vendored third-party skill's license file and attribution in `THIRD_PARTY_NOTICES.md`.
