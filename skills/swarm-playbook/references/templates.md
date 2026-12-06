# Swarm Prompt Templates

## 1. Read-Only Multi-Track Audit Swarm

```text
/swarm Audit <N> areas of <repo> with separate read-only workers (workspace="inherit"):
(1) @<track-1> audits <paths> for <problem>.
(2) @<track-2> audits <paths> for <problem>.
(3) @<track-3> audits <paths> for <problem>.
Every finding must cite a repo-relative path and 1-based line number.
Workers post "@verifier [done]" when finished.
@verifier (default active model, or selective Claude Opus with fallback gemini-4-neon-high) cross-checks every cited path, line number, and command output before posting one ranked summary to @coordinator.
```

## 2. Owned-Path Feature Swarm

```text
/swarm Implement <feature>. Give each editing worker workspace="share":
- @<worker-1> owns <paths>. Must not touch <shared/other paths>. Done when <test command> passes.
- @<worker-2> owns <paths>. Must not touch <shared/other paths>. Done when <test command> passes.
Shared files (<list>) may only be edited via @coordinator.
When done, each author commits in its share and posts "@verifier [done]" with changed files and last 10 lines of test output.
@verifier (workspace="inherit", default active model, or selective Claude Opus with fallback gemini-4-neon-high) reviews diffs against the 4-step DoD, re-runs <test + typecheck commands>, and replies "[accepted]" or "[rejected]" with numbered path:line fixes.
```

## 3. Individual Worker Brief

```text
You are @<name>.
Owns: <paths>.
Must not touch: <paths>.
Task: <one concise sentence>.
Done when: <exact command(s)> pass and <observable result>.
When done, post "@verifier [done]" with:
- files changed
- commands run + last 10 lines of output
- anything unchecked marked "unverified"
If blocked after 2 attempts, stop and tag @coordinator.
```

## 4. 15-Line Executive Post-Run Summary

```text
Summarize this run in at most 15 lines (no filler):
- Changed: <repo-relative path> — <one-line change>
- Verified: <exact command(s)> -> <observed pass/fail + key counts>
- Rejected & fixed: <what @verifier rejected and how it was resolved, or "none">
- Unverified: <anything not checked, or "none">
- Manual check: <the single highest-value thing the user should inspect>
```
