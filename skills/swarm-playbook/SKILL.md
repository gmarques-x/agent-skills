---
name: swarm-playbook
description: >-
  Structured playbook and prompt templates for running verified Antigravity /swarm
  sessions (read-only audits, owned-path feature swarms, peer-to-peer verifier
  handoffs, and 15-line post-run summaries). Use when planning or running a /swarm task.
---

# Swarm Playbook

Use this playbook to keep `/swarm` runs lean, collision-free, and strictly verified.

## When to Use `/swarm` vs. Orchestrator

- **Use Orchestrator (single session, plan -> execute):** Small changes, edits spanning 1-2 files, or tightly coupled work where tasks share schemas, config wiring, or test assertions. Avoids ~4-5x swarm quota overhead.
- **Use `/swarm`:** Work that splits cleanly into 3+ independent tracks (separate modules/services) or multi-area read-only audits where parallel workers don't collide.
- **Proactive bold callout:** Proactively evaluate this split for the user; whenever recommending `/swarm`, highlight it in **bold** on its own line (e.g., **`>>> USE /swarm:`** + 1-line reason) so it stands out immediately when skimming.

## Brief & Workspace Discipline

1. **Scout first on unfamiliar repos:** Run `codebase-mapper` (or read root `AGENTS.md`) before spawning workers so ownership boundaries and test commands are grounded.
2. **Specify four things in every worker brief:**
   - `owns`: exact directories or files the worker may edit
   - `must not touch`: shared configs, lockfiles, or other tracks' paths
   - `done when`: exact command(s) and observable result
   - `handoff`: post `@verifier [done]` with changed files, commands run, and up to 10 lines of output (mark unchecked items `unverified`)
3. **Isolate concurrent writers:** Give parallel editing workers `workspace: "share"` (or `"branch"`). Keep readers and `@verifier` on `workspace: "inherit"`.

## Addressing & Verification

- **`@mention` is a wakeup doorbell, never a CC:** Instruct workers to tag only the next peer (`@verifier [done]`), and tag `@coordinator` only on blockers (>2 failed attempts) or final deliverable completion.
- **Independent verifier:** Default `@verifier` to the active model (`gemini-4-neon-high`) to conserve Claude quota; pin Claude Opus selectively (`swarm(action="models", all=true)`) only when high-stakes complexity justifies it or when requested, switching back to `gemini-4-neon-high` via `swarm(action="model", ...)` immediately if Claude hits quota/capacity.
- **No output = no `[accepted]`:** `@verifier` must open cited `path:line` references, re-run claimed commands, and include observed output before issuing `[accepted]`.

## Templates

Read [templates.md](./references/templates.md) when drafting prompts for:
- Read-only multi-track audit swarms
- Owned-path feature swarms
- Individual worker briefs
- 15-line post-run executive summaries
