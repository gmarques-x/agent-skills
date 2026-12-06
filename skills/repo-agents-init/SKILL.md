---
name: repo-agents-init
description: >-
  Scaffolds or updates a concise, swarm-ready AGENTS.md at a repository root with
  safe commands, path ownership boundaries, done criteria, and never-rules.
  Use when onboarding a repo or preparing it for Orchestrator or /swarm.
---

# Initialize Swarm-Ready `AGENTS.md`

Create or update a compact, stable `AGENTS.md` at the repository root so Orchestrator and `/swarm` workers inherit exact commands, ownership boundaries, and verification rules without burning extra context.

## Steps

1. **Inspect repository & prior project context**:
   - Check root manifests (`package.json`, `pyproject.toml`, `go.mod`, `Cargo.toml`, `Makefile`, `tests/`, CI workflows) to discover real install, build, typecheck, lint, and test commands.
   - Check any configured project knowledge base or architecture docs (`docs/`, `overview.md`, `decisions.md`, if present) for architecture notes and key commands.
   - If an `AGENTS.md` already exists, read it first so existing project-specific rules are preserved.
2. **Verify commands exist before writing**:
   - Confirm every command you plan to list corresponds to an actual script, target, or binary in the repository (do not invent `npm test` or `pnpm lint` if the repo doesn't define them).
3. **Write a compact 5-section `AGENTS.md`**:
   - Keep it well under Antigravity's 24 KB rule cap (aim for ~40-80 lines) and keep its layout stable at the top of prompts to maximize implicit prompt caching:
     1. **`## Project`**: 2-4 lines covering purpose, stack, and main entrypoints.
     2. **`## Commands`**: Exact safe commands agents may run without asking (install, test, typecheck, lint, build).
     3. **`## Ownership`**: Directory/module boundaries and shared files that require `@coordinator` or `@verifier` sign-off.
     4. **`## Done means`**: Required checks, repo-relative `path:line` citation rule, and observed command output requirement.
     5. **`## Never`**: Secrets/env guardrails (`.env*`), no pushing/deploying without explicit request, no editing outside owned paths, no fabricated measurements.
4. **Validate**:
   - Re-read the generated `AGENTS.md` to confirm zero secrets, accurate paths, and valid commands, and note the path in your summary.
