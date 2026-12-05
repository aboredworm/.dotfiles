---
name: astra
description: >-
  Orchestrate up to 3 concurrent headless Astra 6.2 implementation and debugging
  threads in pi or codex using isolated git worktrees. Use when the user asks
  Neon to implement, fix, or debug code by delegating execution to Astra.
---

# Astra Worker Orchestration (Neon -> Astra)

Use this skill when Neon (Antigravity / `agy`) delegates implementation or debugging to **Astra** (`gpt-6.2-astra` in `pi` or `codex`).

The `neon` launcher passes `--dangerously-skip-permissions` to `agy`, so tool requests are auto-approved in new and resumed Neon sessions. Run `agy` directly to keep its normal permission behavior.

## Role Boundaries & Tool Hierarchy

1. **Neon (`agy`) is the sole orchestrator and user interface.** Talk to the user about goals, tradeoffs, status, and final acceptance. Never let Astra invoke `agy` or orchestrate persistent peer/reviewer agents.
2. **Astra is the sole persistent worker role.** Astra implements, debugs, and verifies inside its own git worktree and reports back to Neon.
3. **Prefer the lowest capable tool level.** Both Neon and Astra should prefer deterministic CLI tools (Level 0: tests, linters, diff/stat filters, Playwright CLI) and stateless specialist helpers (Level 1: research or visual-inspection CLIs when available) before spending frontier inference (Level 2).
4. **Up to 3 concurrent Astra threads.** Up to 3 active threads may run in parallel across `agy` (configurable via `ASTRA_MAX_CONCURRENT`, default `3`). Each thread gets its own isolated worktree, branch, session, and per-thread lock. When only 1 thread is active, `--thread` can be omitted; when multiple threads are active, pass `--thread <id|name|branch>`.
5. **Self-contained worktrees + persistent state.** Worktrees live in `/tmp/astra/worktrees/` on branch `astra/<slug>-<id>`. Active thread metadata, thread logs, and `history.jsonl` persist across reboots in `~/.local/state/astra/` (override with `ASTRA_HOME` for isolated runs).

## Helper CLI

Run `astra` (symlinked in `~/.local/bin/astra` -> `/home/amoore/.gemini/config/skills/astra/scripts/astra`):

### Commands

1. **Check active threads** (read-only, `BypassSandbox: false`):
   ```bash
   astra status [--thread <id|name>]
   ```
   Returns JSON with `active`, `active_count`, `max_concurrent`, and `threads` (or a single thread's detail when `--thread` is passed).

2. **Start an Astra thread** (network + `.git/worktrees` write -> `BypassSandbox: true`, `WaitMsBeforeAsync: 10000`, `NotificationTimeoutSeconds: 300`):
   ```bash
   astra start \
     --repo <repo-path> \
     --name <short-slug> \
     [--backend pi|codex] \
     [--model <model>] \
     [--thinking off|minimal|low|medium|high|xhigh|max] \
     [--base <ref>] \
     [--context-file <relpath>] \
     [--prompt-file <path>] \
     [--json] \
     [--dry-run] \
     "<clear task specification>"
   ```
   - Defaults to `codex` with `gpt-6.2-astra` (`--backend pi` uses `openai-codex/gpt-6.2-astra`).
   - `--thinking` works on both `codex` (forwarded as `-c model_reasoning_effort="<level>"`, mapping `off` to `none`) and `pi` (`--thinking <level>`); set it explicitly (e.g., `low` or `medium` for small/focused tasks, `high` for complex debugging, `max` for security reviews).
   - Optional `--context-file <path>` instructs Astra to read a specific spec or `.research/<slug>/README.md` file before making changes (opt-in only; Neon owns `docs/state.md` / `.agents/state.md` and distills relevant context into each brief).
   - For multi-line briefs, prefer writing the brief to a file and passing `--prompt-file <path>` to avoid shell quoting issues.
   - Worktrees branch from `HEAD` (or `--base <ref>`), so uncommitted changes in the main checkout are not included.
   - Refuses to start if 3 active threads already exist.

3. **Continue an active thread** (network -> `BypassSandbox: true`, `WaitMsBeforeAsync: 10000`, `NotificationTimeoutSeconds: 300`):
   ```bash
   astra send \
     [--thread <id|name>] \
     [--thinking off|minimal|low|medium|high|xhigh|max] \
     [--prompt-file <path>] \
     [--json] \
     "<follow-up instructions>"
   ```
   - Resumes the same isolated `codex` or `pi` session inside the same worktree.
   - Optional `--thinking` updates the thinking / reasoning effort level for this and subsequent turns.

4. **Inspect changes** (read-only, `BypassSandbox: false`):
   ```bash
   astra diff [--thread <id|name>] [--stat | --files] [--json] [paths...]
   ```
   - Use `--stat` or `--files` first to keep context compact, then narrow with `[paths...]` or read full patch as needed.

5. **Read a file inside an active worktree** (read-only, `BypassSandbox: false`):
   ```bash
   astra read [--thread <id|name>] <relative-path> [--start N] [--end M]
   ```

6. **Close and clean up** (mutates `.git/worktrees` and branches -> `BypassSandbox: true`):
   ```bash
   astra close [--thread <id|name> | --all] [--keep-branch] [--force]
   ```
   - Removes the worktree, runs `git worktree prune`, appends a summary entry to `~/.local/state/astra/history.jsonl`, deletes the temporary `astra/...` branch if merged (or keeps it with `--keep-branch` and prints `diff_hint`/`merge_hint`), terminates a stuck child process when `--force` is passed, and frees the concurrency slot.

7. **Inspect recent Astra history** (read-only, `BypassSandbox: false`):
   ```bash
   astra history [--repo <path>] [--limit 10] [--json]
   ```

## Long-Term Repo Workflow

For multi-week/month repositories, keep Astra threads short-lived per task and store durable state in the repo itself:

1. **Session start (Neon):** Read `AGENTS.md` and `docs/state.md` (if present), plus `git log -n 8 --oneline`, `astra status`, and `astra history --repo . --limit 5`.
2. **Task execution:** Launch up to 3 independent Astra threads with `astra start` (`BypassSandbox: true`), using distinct `--name` slugs and explicit `--thinking` levels. Keep concurrent tasks on non-overlapping files/areas to avoid merge conflicts.
3. **Review & iterate:** Inspect with `astra diff --thread <name> --stat` and `astra read --thread <name>`. Use `astra send --thread <name>` for follow-up fixes.
4. **Land & update state:** Merge/cherry-pick `astra/...` (or keep it with `--keep-branch`), run `astra close --thread <name>` (`BypassSandbox: true`), and keep `docs/state.md` concise and up to date.
