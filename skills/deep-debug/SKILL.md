---
name: deep-debug
description: >-
  Measurement-first debugging and performance investigation workflow: capture numeric
  baseline, time each stage, audit boring system layers (disk, permissions, env,
  hooks, caches, DNS), prove root cause before fixing, and verify before/after.
  Use for stubborn bugs, slowdowns, or environment-specific failures.
---

# Deep Debug (Measurement-First)

For stubborn bugs, performance regressions, or machine-specific failures. Never guess or apply speculative fixes before measuring where the time or failure actually occurs.

## Steps

1. **Reproduce with exact numbers**:
   - Capture the failing command, exit code, error message, or exact latency/size baseline (e.g., `6.3s` total, `exit 1`, `3/12` failing runs).
2. **Measure and rank stages before theorizing**:
   - Time or instrument each phase of the execution path and build a ranked table showing each stage's measured share of the delay or failure.
3. **Audit the boring system layers**:
   - Check non-obvious environmental layers alongside application code:
     - **Filesystem & disk:** mount options, APFS/ext4/SMB latency, symlinks, temp dirs
     - **Permissions & sandbox:** macOS TCC / Full Disk Access, file modes, terminal sandbox boundaries
     - **Environment & startup:** `PATH` order, env vars, `.zshrc`/shell startup, Antigravity `hooks.json`
     - **Caches & state:** stale lockfiles, build caches, launchd/systemd daemons, DNS/TLS
4. **Prove one dominant root cause**:
   - Verify the causal link with an isolated check or toggle before editing production code.
5. **Apply the minimal fix**:
   - Change only what addresses the proved cause.
6. **Verify before/after**:
   - Re-run the baseline reproduction and regression tests, reporting exact before/after numbers and the verification command output.
