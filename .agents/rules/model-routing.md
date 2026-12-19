# Model Routing & Delegation

Shared template file: keep it identical in every repository. What counts as hard or high-risk work in this repository is listed under "Delegation" in `.agents/rules/repo-context.md`.

## Routing

The main session orchestrates on Opus at medium effort (`.claude/settings.json`). Delegate only when a task is large enough to repay a cold start: an agent re-reads everything it needs. Start each dispatch at the cheapest row that fits and escalate on evidence. This table is the explicit instruction to pass `model` and `effort` on Agent calls; it overrides model advice and `general-purpose` agent types in skill templates.

| Work | Agent | Model / effort |
| :--- | :--- | :--- |
| Tests, lint and format checks | none: run `bash tools/dev/verify.bash` | no model |
| One small edit, or a lookup you already have context for | none: do it inline | session |
| Locate code across many files | `Explore` | haiku / medium (default) |
| Transcription: the brief contains the code, or a mechanical fix in 1-2 files | `implementer` | haiku / high |
| Normal task: clear brief, several functions or files | `implementer` | sonnet / medium (default) |
| Hard task (see "Delegation" in `repo-context.md`) | `implementer` | sonnet / high |
| Task review | `reviewer` | sonnet / high (default) |
| Scoped re-review of a small fix | `reviewer` | sonnet / medium |
| High-risk review (see "Delegation" in `repo-context.md`), or the final review of a multi-task plan | `reviewer` | opus / high |

## Rules

- **Escalate one step** (haiku/high -> sonnet/medium -> sonnet/high -> opus/medium -> opus/high) after BLOCKED, the same gate failing twice, or a third fix round. Do not retry the same tier with the same information. Return to the table's row for the next task.
- `xhigh`, `max`, and `fable` need the user's request.
- **Start a fresh agent for every fix round and re-review**, including where skill templates say to resume. Write the findings to a fix brief and pass its path plus the report and diff paths. Resume an agent only to answer its question or for a quick correction within 5 minutes: a resumed agent reloads its whole history.
- Split a task that adds more than about ten functions into sequential dispatches, then review the combined diff once. Never run two writing agents on the same files.
- Pass file paths, not pasted content. Keep plans in `.agents/plans/`, and briefs, reports and review diffs in `.superpowers/` (git-ignored). Use `/clear` between unrelated tasks.
- **Output discipline**: never stream raw test, build or lint output into context. `verify.bash` prints one line per passing gate and only the relevant errors for a failing one; grep the log it names instead of reading it whole. Redirect other noisy commands to a file under `.superpowers/` and grep that.
- `bash tools/dev/verify.bash <gate>...` runs a subset and `--list` shows the gates. In PowerShell, `bash` may resolve to WSL: use Git Bash.

## Using This In Another Repository

1. Copy unchanged: `.agents/rules/model-routing.md`, `.claude/agents/{Explore,implementer,reviewer}.md`, `.claude/settings.json` (merge if one exists), and `tools/dev/verify.bash`.
2. Write `tools/dev/verify.conf.bash` with that repository's gates, and a "Delegation" section in its `.agents/rules/repo-context.md`.
3. Add `@.agents/rules/model-routing.md` to `CLAUDE.md` and `.superpowers/` to `.gitignore`.
