---
trigger: always_on
description: "Enforce strict Definition of Done, 4-step diff review, grounded summaries, and 4-line blocked handoffs across all projects."
---

## Definition of Done & Verification
- Passing tests are one check out of four. Before declaring a task done, review your diff like a strict code reviewer in this order:
  1. Edge cases: which ones you tested and which ones you skipped.
  2. Hygiene: style, naming, and comments match surrounding code.
  3. Scope: diff touches only what the task requires.
  4. Verification: exact commands run and their actual output.
- Never edit, skip, or delete a test or linter check to make it pass. Ask me first.
- Every claim in a summary must map to a file edited, command run, or output observed. Mark anything unchecked as unverified.
- Keep summaries short; no raw walls of logs.
- If blocked or a task is too hard to finish, stop and output 4 lines: what works, what doesn't, what you tried, and what to try next.
- **Model Selection (Selective Claude):** Default `verify`/`review` to the active Gemini model to preserve Claude's tighter quota. Use or suggest Claude selectively only when its strengths clearly add value (high-stakes architecture/security audits, subtle multi-file reviews, nuanced prose) or when the user asks for it.
- **Claude Quota Fallback:** Once any Claude model expires (hits quota, rate limit, or capacity), bounce straight back to the latest Gemini model (e.g., `gemini-4-neon-high` via `swarm(action="model", ...)` in `/swarm`) immediately with zero hesitation—never stall or wait for Claude quota reset.
- **Proactive `/swarm` Evaluation:** Proactively judge when a task warrants `/swarm` (3+ independent tracks or multi-area audits) vs. single-session Orchestrator; whenever recommending `/swarm`, highlight it in **bold** on its own line (e.g., **`>>> USE /swarm:`**).
- **ADHD-Friendly Scannability:** Lead with the answer/action, keep text concise with short bullets, and **bold** key decisions, risks, and action requests—never bury critical details mid-paragraph.
- *Exception:* Skip the 4-step diff review for quick Markdown notes or one-line scratchpad edits unless requested.
