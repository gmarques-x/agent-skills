# agent-skills

## Project
Standalone, portable AI agent toolkit (`SKILL.md` skills, global rules, subagents, and `impeccable` hooks) with a non-destructive multi-agent installer for Antigravity/Gemini (`~/.gemini`), Claude Code (`~/.claude`), and Codex (`~/.agents`, `~/.codex`).

- Entrypoints: `install.sh`, `bin/config-merge.py`, `bin/agent-skills-doctor`, `bin/install-tui.py`
- Content: `skills/` (19 portable skills), `agents/` (3 subagents), `rules/` (2 global rules), `hooks/` (2 hook snippets)
- Bonding seam: registers `~/.config/dotfiles/doctor.d/agent-skills` for `dotfiles` (`dots-doctor`)

## Commands
Safe read-only and sandboxed verification commands:
- Run full test suite (sandboxed temp `$HOME`):
  `bash tests/install.test.sh`
- Syntax-check shell & Python scripts:
  `bash -n install.sh bin/agent-skills-doctor tests/install.test.sh && python3 -m py_compile bin/config-merge.py bin/install-tui.py`
- Run read-only health check against current `$HOME`:
  `bash bin/agent-skills-doctor`
- Preview Zen TUI without modifying the system:
  `./install.sh --demo`

## Ownership
- `skills/`, `agents/`, `rules/`, `hooks/`: portable public agent assets (must contain zero personal vault paths or secrets)
- `bin/config-merge.py`: stdlib-only non-destructive JSON & Markdown marked-block merger
- `bin/install-tui.py`: vendored shared Zen TUI (keep protocol-compatible with sibling repos)
- `install.sh`, `bin/agent-skills-doctor`, `tests/install.test.sh`: installer, health check, and sandboxed test suite

## Done means
- `bash tests/install.test.sh` passes with 0 failures (covers install, coexistence with `second-brain`, legacy symlink migration, idempotency, and `--uninstall`).
- Zero secrets, tokens, private keys, or hardcoded personal paths (`/Users/...`, personal vault paths) in tracked files.
- Every claim cites exact repo-relative `path:line` and observed command output.

## Never
- Never symlink the parent `skills/` or `agents/` directories — ALWAYS create per-skill / per-file symlinks so sibling repos (`second-brain`, user skills) coexist cleanly.
- Never overwrite whole `GEMINI.md`, `CLAUDE.md`, `AGENTS.md`, `hooks.json`, or `settings.json` files — always merge via `bin/config-merge.py`.
- Never commit `.env*`, API keys, tokens, private keys, or personal vault paths (this repository is public).
- Never push to GitHub unless explicitly requested.
