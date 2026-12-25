---
trigger: always_on
---

# Model Routing & Delegation

Shared template file: keep it identical in every repository. What counts as hard or high-risk work in this repository is listed under "Delegation" in `.agents/rules/repo-context.md`.

## Routing

The main session orchestrates on the default session model (Claude Code: Opus at medium effort via `.claude/settings.json`; Gemini/Antigravity: session model). Delegate only when a task is large enough to repay a cold start: a subagent re-reads everything it needs. Start each dispatch at the cheapest row that fits and escalate on evidence. This table is the explicit instruction to pass `model`/`effort` (Claude Code) or `TypeName`/`Model` (Gemini/Antigravity) on subagent calls; it overrides model advice and `general-purpose` agent types in skill templates.

| Work | Claude Code (`Agent` / `model` & `effort`) | Gemini / Antigravity (`TypeName` / `Model`) |
| :--- | :--- | :--- |
| Tests, lint and format checks | none: run `bash tools/dev/verify.bash` | none: run `bash tools/dev/verify.bash` |
| One small edit, or a lookup you already have context for | none: do it inline (session) | none: do it inline (session) |
| Locate code across many files | `Explore` / `haiku` (`medium`) | `research` / `flash_lite` |
| CI / `gh` log, release, or external artifact triage | `Explore` / `haiku` (`high`) | `self` / `flash` (read-only; `research` has no network) |
| Transcription: brief contains the code, or a mechanical fix in 1-2 files | `implementer` / `haiku` (`high`) | `self` / `flash_lite` |
| Normal task: clear brief, several functions or files | `implementer` / `sonnet` (`medium`) | `self` / `flash` |
| Hard task (see "Delegation" in `repo-context.md`) | `implementer` / `sonnet` (`high`) | `self` / `inherit` |
| Task review | `reviewer` / `sonnet` (`high`) | `research` / `inherit` |
| Scoped re-review of a small fix | `reviewer` / `sonnet` (`medium`) | `research` / `flash` |
| High-risk review (see "Delegation" in `repo-context.md`), or final review of a multi-task plan | `reviewer` / `opus` (`high`) | `research` / `pro` |

## Rules

- **Escalate one step** after `BLOCKED`, the same gate failing twice, or a third fix round — never retry the same tier with the same information, and return to the table's row for the next task:
    - Claude Code: `haiku/high -> sonnet/medium -> sonnet/high -> opus/medium -> opus/high` (`xhigh`, `max`, and `fable` require explicit user request).
    - Gemini / Antigravity: `flash_lite -> flash -> inherit -> pro` (`XHigh` tiers require explicit user request).
- **Shared role contracts**: Claude Code loads `.claude/agents/{Explore,implementer,reviewer}.md` natively. Gemini/Antigravity `research` and `self` dispatches should follow those same role contracts (read-only `path:line` search or `<=40`-line CI/log root-cause summary for `Explore` / read-only `self`, single-task `verify.bash` + `BLOCKED` reporting for `implementer`, diff-only spec/quality verdicts for `reviewer`).
- **Start a fresh agent for every fix round and re-review**, including where skill templates say to resume. Write the findings to a fix brief and pass its path plus the report and diff paths. Resume an agent only to answer its question or for a quick correction within 5 minutes: a resumed agent reloads its whole history.
- **Parallelism & batching**: Split a task that adds more than about ten functions into sequential dispatches, then review the combined diff once. Never run two writing agents on the same files. In Antigravity, use `run_workflow` for large independent fan-outs instead of sequential loops.
- **Context hygiene**: Pass file paths, not pasted content. Keep plans in `.agents/plans/`, and briefs, reports, and review diffs in `.superpowers/` (git-ignored). Use `/clear` (Claude Code) or `/compact` (Antigravity) between unrelated tasks and after heavy investigation before implementation.
- **Output discipline**: Never stream raw test, build, lint, or CI log output into context, and never `read_file` truncated tool-output logs whole — filter saved logs via script to `<50` stripped lines. `verify.bash` prints one line per passing gate and only the relevant errors for a failing one; grep the log it names instead of reading it whole. For GitHub Actions failures, prefer `gh run view <id> --job <job_id> --log-failed` over `--log` and strip `<job>\t<step>\t<timestamp>` / ANSI prefixes. Redirect noisy commands to `.superpowers/` in UTF-8 (in Windows PowerShell 5.1, never use `>`, which writes UTF-16LE BOM; use `Out-File -Encoding utf8` or write via Python).
- **Async commands**: Keep probe scripts under `10s` (parallelize network calls) so they return synchronously; when a command backgrounds, end the turn immediately rather than issuing filler tool calls before the completion wakeup.
- `bash tools/dev/verify.bash <gate>...` runs a subset and `--list` shows the gates. In PowerShell, `bash` may resolve to WSL: use Git Bash.

## MCP & Tooling Efficiency

- **Use available valid MCP tools** when configured in the active Claude or Gemini/Antigravity harness (for example, GitHub MCP for issues/PRs/runs, docs/Context7 MCP for upstream documentation, or git/filesystem MCPs) over brittle web scraping or ad-hoc `curl`; keep `bash tools/dev/verify.bash` and `gh` CLI as deterministic fallbacks when no matching MCP is active.
- **Scope MCP access on subagents**: Grant MCP tools only to subagents whose task actually requires external/MCP lookups (e.g., `EnableMCPTools: true` only on demand); keep local search, implementation, and diff-review subagents lean without unnecessary MCP schema overhead.
- **Bound MCP output**: Request targeted slices (specific issue/PR/run/doc section and small result limits) rather than pulling full logs or large payloads into context.

## Using This In Another Repository

1. Copy unchanged: `.agents/rules/model-routing.md`, `.claude/agents/{Explore,implementer,reviewer}.md`, `.claude/settings.json` (merge if one exists), `GEMINI.md`, and `tools/dev/verify.bash`.
2. Write `tools/dev/verify.conf.bash` with that repository's gates, and a "Delegation" section in its `.agents/rules/repo-context.md`.
3. Add `@.agents/rules/model-routing.md` to `CLAUDE.md` and `GEMINI.md`, and add `.superpowers/` to `.gitignore`.
