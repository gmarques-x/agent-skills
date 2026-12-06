---
name: review
description: >-
  Runs a strict 4-step Definition of Done diff review and verification (edge cases, hygiene, scope,
  verification) natively in Antigravity. Use when the user invokes /review or runs any verify/review task.
---

# Strict 4-Step Diff Review

Audit the current repository diff against the global Definition of Done rules natively inside Antigravity.

## Model Routing

- **Default to the Active Model**: Run routine `review` and `verify` tasks on the active Gemini model (e.g., `gemini-4-neon-high`) to conserve Claude's tighter usage quota.
- **Selective Claude Escalation**: Recommend or pin Claude Opus selectively only when its strengths clearly justify the quota (high-stakes security/architecture audits, subtle multi-file refactors, nuanced prose) or when the user explicitly requests Claude. Highlight any model-switch recommendation in **bold** on its own line.
- **Claude Quota Fallback**: Once any Claude model expires (hits quota, rate limit, or capacity), bounce straight back to `gemini-4-neon-high` (`swarm(action="model", ...)` in `/swarm`) immediately without stalling.
- **In a `/swarm` session (coordinator)**: Keep `@verifier` on the default model unless the task specifically justifies calling `swarm(action="models", all=true)` to pin Claude Opus (`workspace="inherit"`). Do not require external `claude` CLI or separate subscriptions.

## Review Steps

1. **Gather diff & status**:
   - Run `git status --short` and `git diff` (plus `git diff --cached` if staged changes exist, or the user-specified commit/branch range).
   - Skip the 4-step review only for quick Markdown notes or one-line scratchpad edits unless explicitly requested.
2. **Audit in strict order**:
   1. **Edge cases**: Which edge cases were tested, and which remain untested or skipped?
   2. **Hygiene**: Do style, naming, error handling, and comments match the surrounding codebase?
   3. **Scope**: Does the diff touch only what the task requires, with no stray edits or dead code?
   4. **Verification**: Which exact commands were run, what were their observed outputs, and are any tests/linter checks skipped, weakened, or unverified? (Never edit, skip, or delete a test or linter check to make it pass.)
3. **Cross-check citations & re-run checks**:
   - Open every cited repo-relative file path and verify every 1-based line number against actual file contents.
   - Re-run every test, typecheck, build, or lint command claimed to pass and paste up to the last 20 lines of observed output (no observed output = cannot accept).
4. **Report concisely with an explicit verdict**:
   - Cite exact file paths, 1-based line numbers, commands, and observed outputs; mark anything unchecked as `unverified`.
   - Keep findings short with no raw walls of logs.
   - Close with `[accepted]` or `[rejected]`. If `[rejected]`, provide a numbered list of fixes naming the exact `path:line` (and note when missing acceptance criteria require a plan fix). Never write vague sign-offs like "looks good".
