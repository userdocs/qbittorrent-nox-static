---
description: Audit a target script against its documented behaviour, fix confirmed bugs, verify, and stop
argument-hint: <target_script> [base_ref]
---

Target (`<target_script> [base_ref]`): `$ARGUMENTS`

Read `.agents/skills/script-audit/SKILL.md`, `.agents/rules/repo-context.md`, `AGENTS.md`, and `MEMORY.md` (if present) first, then execute `.agents/skills/script-audit/SKILL.md` on the target script strictly (Phases 0–4, then STOP; run Phase 5 only if a later user reply explicitly says `run phase 5`).
