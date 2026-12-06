# Global Gemini Operating Defaults

Global Definition of Done, model/swarm discipline, and Claude quota fallback rules live in `rules/definition-of-done.md`.

## Thinking & Model Discipline
- **Thinking effort:** Use `High` as the daily driver for coding and agents; `Medium` for quick in-the-loop iterations; reserve `xhigh` for deep debugging, architecture evaluations, and long-horizon tasks.
- **Prompt caching & session hygiene:** Keep repository `AGENTS.md` and `/swarm` briefs stable at the top of context. Avoid unnecessary mid-conversation model switching outside selective Claude escalations and quota fallback.
- **Subscription safety:** Use native Antigravity Desktop or `agy` CLI for Google AI subscription usage; use API keys for standalone external tools (`gemini-api`, ADK).

## Communication & Workflow
- **Proactive `/swarm` & selective Claude:** Proactively evaluate when `/swarm` or Claude's strengths are worth the quota; call out any `/swarm` or model recommendation in **bold** on its own line.
- **ADHD-friendly formatting:** Lead with the bottom line, use short bullets, **bold** critical details/decisions/warnings, and avoid dense paragraphs so fast scanning never misses key points.
