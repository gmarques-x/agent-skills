# agent-skills

## Project
Lean, portable skills-only toolkit and non-destructive multi-agent installer for Antigravity/Gemini (`~/.gemini/config/skills`), Claude Code (`~/.claude/skills`), and Codex (`~/.agents/skills`).

- Entrypoints: `install.sh`, `bin/agent-skills-doctor`, `bin/sync-demolab`, `bin/install-tui.py`
- Content: `skills/` (5 portable skills: `deep-research`, `gemini-frontend-design`, `nano-banana-parallax`, `repo-agents-init`, `break-ui`)
- Bonding seam: registers `~/.config/dotfiles/doctor.d/agent-skills` for `dotfiles` (`dots-doctor`)

## Commands
Safe read-only and sandboxed verification commands:
- Run full test suite (sandboxed temp `$HOME`):
  `bash tests/install.test.sh`
- Syntax-check shell & Python scripts:
  `bash -n install.sh bin/agent-skills-doctor bin/sync-demolab tests/install.test.sh && python3 -m py_compile bin/install-tui.py`
- Run read-only health check against current `$HOME`:
  `bash bin/agent-skills-doctor`
- Preview upstream Google `demolab` sync without editing files:
  `./bin/sync-demolab --dry-run`
- Preview Zen TUI without modifying the system:
  `./install.sh --demo`

## Ownership
- `skills/`: vendored Google Gemini `demolab` skills (Apache-2.0, synced via `bin/sync-demolab`), `break-ui` (MIT), and `repo-agents-init` (MIT) — zero personal vault paths or secrets
- `bin/install-tui.py`: vendored shared Zen TUI (keep protocol-compatible with sibling repos)
- `install.sh`, `bin/agent-skills-doctor`, `bin/sync-demolab`, `tests/install.test.sh`: installer, health check, upstream syncer, and sandboxed test suite

## Done means
- `bash tests/install.test.sh` passes with 0 failures (covers install, idempotency, coexistence, foreign-symlink backup, legacy relative/absolute dir migration, partial `--skills` + doctor, `--uninstall`, `sync-demolab --dry-run`, zero-leak checks, and Zen TUI FD protocol).
- Zero secrets, tokens, private keys, or hardcoded personal paths (`/Users/...`, personal vault paths) in tracked files.
- Every vendored third-party skill retains its license file and attribution in `THIRD_PARTY_NOTICES.md`.
- Every claim cites exact repo-relative `path:line` and observed command output.

## Never
- Never symlink the parent `skills/` directories — ALWAYS create per-skill symlinks so sibling repos (`second-brain`, user skills) coexist cleanly.
- Never touch global agent config files (`GEMINI.md`, `CLAUDE.md`, `AGENTS.md`, `hooks.json`, `settings.json`) — this repo is skills-only.
- Never commit `.env*`, API keys, tokens, private keys, or personal vault paths (this repository is public).
- Never push to GitHub unless explicitly requested.
