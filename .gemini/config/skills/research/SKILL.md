---
name: research
description: >-
  Run a stateless Level-1 evidence-acquisition researcher that gathers sources,
  extracts cited findings, and writes a reusable packet to .research/<subfolder>/.
  Use when Neon or Astra needs external docs, specs, rules, or references saved
  to disk without filling frontier context.
---

# Evidence-Acquisition Research Skill

Use this skill to offload web research, document downloading, and source extraction to a stateless, lightweight model that writes a persistent evidence packet into `.research/<slug>/`.

## Role & Ownership

- **Default owners:** Neon for requirements/domain research; Astra for implementation-specific API/spec research. Both can invoke `research` directly.
- **Stateless & isolated:** Runs with `cwd` locked to `.research/<slug>/` (not the repo root) and strips common cloud/database/token environment variables so untrusted web content stays isolated from your codebase and credentials.
- **Evidence, not architecture:** The researcher gathers, downloads, cites, and organizes evidence. Neon and Astra still make design and implementation decisions.

## Helper CLI

Run `research` (symlinked in `~/.local/bin/research` -> `/home/amoore/.gemini/config/skills/research/scripts/research`) with `BypassSandbox: true` (needs network access and writes to `.research/<slug>/`):

```bash
research \
  --query "Official Ticket to Ride US base game rules and map parity" \
  [--name ticket-to-ride-us] \
  [--output .research/ticket-to-ride-us] \
  [--criteria "Extract route table into data/routes.json and save official rulebook PDF"] \
  [--backend agy|pi|codex] \
  [--model gemini-4-hydrogen-medium] \
  [--timeout 300] \
  [--json] \
  [--dry-run]
```

- **Default output:** `<repo-root>/.research/<slug>/` (created automatically with `data/` and `sources/`).
- **Default backend/model:** `agy` with `gemini-4-hydrogen-medium` (override with `--model`, e.g., `gemini-3.8-flash-medium`, or `RESEARCH_AGY_MODEL`).

## Expected Packet Layout

```text
.research/<slug>/
├── README.md          # Concise index & summary (read this first)
├── sources.json       # Source manifest with URLs, dates, local paths, authority
├── findings.md        # Cited facts/rules referencing [src-N, page/section]
├── ambiguities.md     # Unresolved contradictions or missing information
├── data/              # Structured JSON/CSV extractions (when applicable)
└── sources/           # Raw downloaded originals (PDFs, images, snapshots)
```

## Recommended Workflow

1. Check if `.research/<slug>/README.md` already exists before re-running research.
2. Run `research --query "..." --name <slug>` (`BypassSandbox: true`, `WaitMsBeforeAsync: 10000`, `NotificationTimeoutSeconds: 300`).
3. Read `.research/<slug>/README.md` and `ambiguities.md` first; pull `findings.md`, `data/*`, or raw `sources/*` on demand.
4. When delegating implementation to Astra, point Astra at the relevant `.research/<slug>/` files (or pass `--context-file .research/<slug>/README.md`).
