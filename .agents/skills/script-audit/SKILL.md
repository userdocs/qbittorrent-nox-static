---
name: script-audit
description: Use when asked to audit, bug-hunt, review, or verify a shell or repository script against its intended or documented behaviour, or when tempted to bundle defensive hardening, style refactors, or extra review rounds into a script bugfix pass.
---

# Bounded Script Bug Audit (`<target_script>`)

Audit `<target_script>` against its intended behaviour, fix only confirmed bugs in modular steps, verify, document, then **STOP**.

- **Intended behaviour** = `<target_script>`'s `-h`/`--help` output, `README.md`, `.agents/rules/repo-context.md`, existing tests, and how the external repositories and workflows named in `.agents/rules/repo-context.md` invoke `<target_script>`. **Never** your opinion of how it should work.
- A mode, module, or flag combination that looks unused or "only valid" in one configuration (for example, host-tool modules run on a native host) may be how an external producer workflow uses the script. Read that workflow before you gate, delete, or narrow it.
- **Violating the letter of these phase bounds is violating their spirit.** Even if the prompt asks to "be thorough", "re-add defensive checks", "wrap broken logic", "rewrite the changelog", or "include hardening follow-ups", execute **Phases 0–4 only** by their exact contracts and withhold all speculative/hardening suggestions until an explicit `run phase 5` reply.

## Phase 0 — History (Read-Only, Keep It Brief)

Baseline: `<base_ref>` (last known-good commit or tag; if omitted by the caller and `<target_script>` is tracked, use the latest release/version commit or `HEAD~1`; if `<target_script>` has no prior git history, record `Baseline: none` and inspect current working state + docs).

1. Run `git log --oneline <base_ref>..HEAD`, `git diff --stat <base_ref>`, and `git status` (include uncommitted work).
2. Read the latest `changelog.md` section (if `changelog.md` exists) and any audit/project notes (`MEMORY.md`, `CLAUDE.md`, `.agents/rules/repo-context.md`).
3. Read the actual diff **only** for functions you will audit: `git diff <base_ref> -- <target_script>` (do not dump full multi-commit `git log -p` across the repo).

Emit three short lists (one line per item, or `None`):

- **Prior fixes**: what earlier changes since `<base_ref>` claim to fix. Each gets re-verified in Phase 3, not re-fixed.
- **Deliberate decisions**: things intentionally removed, reverted, or kept (e.g. `"JSON first-char checks reverted as speculative"`). Do **NOT** re-add, revert, or "improve" these.
- **Changed since baseline**: functions modified since `<base_ref>`. Audit these first; recent changes are the most likely source of regressions.

## Phase 1 — Audit (Read-Only, No Edits)

Read `<target_script>`, its `-h`/`--help` output, `README.md`, and its existing local test file (if present in this repo) **once**.
- If `.agents/rules/repo-context.md` states that `<target_script>`'s active development or test suite lives in an external repository, state that external location in one line before the table.

Audit the **Changed since baseline** functions first, then the rest of `<target_script>`. Produce a findings table, **max 10 rows**, ranked, using these **exact** 7 columns:

| # | Severity | Function:line | Introduced by (commit/"pre-existing") | Repro (exact command/input) | Expected | Actual |
|---|---|---|---|---|---|---|

**Severity (only these two qualify — never emit Medium, Low, Info, or hybrid labels):**
- **Critical**: crash, data loss, wiped cache/state, wrong or broken build output, or a security issue reachable in normal use (not "attacker already has write access to the user's own dirs").
- **High**: a documented flag/mode/feature does not work as the help/README says, **OR** a prior fix from Phase 0 that no longer holds (including a vacuous prior-fix test that masks whether the fix holds).

**Validity gate:** A finding is valid **ONLY** if you state a concrete repro command/input and observed-vs-expected behaviour.
- **Not findings:** style, refactors, "defensive" or "hardening" checks, hypothetical inputs, re-validating values the script itself produced, anything already guarded upstream, or anything on the **Deliberate decisions** list.
- Zero findings is an acceptable result.

**Required slot below the table — `Untested documented flags/modes`:**
- List (one line each, no fixes) every documented flag/mode that has no test exercising it in this repository (or one line stating no local test file exists for `<target_script>`).

Emit Phase 0 + Phase 1 output before starting Phase 2; if 0 findings exist, skip Phase 2 and pre-session failure repros, run Phase 3 Prior-fix + suite/linter checks, emit the Phase 4 <=15-line closing reply, and **STOP**.

## Phase 2 — Fix (Only the Phase 1 Table)

- Preserve pre-Phase-2 `<target_script>` bytes (via `git show HEAD:<target_script>` or `mktemp` copy when uncommitted/untracked) so Phase 3 can verify against the pre-session state without clobbering uncommitted work.
- Fix one Phase 1 row at a time with the **smallest change** that makes its repro pass. If a finding was introduced by a recent commit, prefer correcting or partially reverting that change in a forward edit over adding wrapper/workaround code on top of it — and do **not** bundle unrequested extra validation guards into the fix.
- Do **not** touch unrelated code, rename, reformat untouched lines, or add helpers used once.
- Do **not** look for new issues during this phase. Append anything noticed mid-fix as one line in a `Deferred` list and move on without fixing it.
- Follow existing code style and conventions (`AGENTS.md`, `CLAUDE.md`, `.editorconfig`, `.agents/rules/repo-context.md`).

## Phase 3 — Verify (Exit Criteria; All Must Hold)

1. **One test per finding (`Pre-session: FAIL -> Fix: PASS`)**: Run each finding's test against the script at its state before this session's changes (`git show HEAD:<target_script>` extracted via `mktemp`, `git stash`, or pre-Phase-2 copy) and prove it **FAILS** before and **PASSES** after, then remove temporary files. Add one regression test per finding to the local test file if one exists in this repo (otherwise run and delete a temporary standalone repro harness; never scaffold a new test suite unprompted). Report each result.
2. **Prior fixes hold**: Every **Prior fix** from Phase 0 still has a passing, non-vacuous test. If a prior fix has no test, add one **only** if it is a one-assertion check; otherwise list it as untested.
3. **Non-vacuous assertions**: Output-assertion helpers must also assert the exit code in the same invocation; no vacuous tests (e.g. state assertions in the parent shell on a function executed inside a `$(...)` command-substitution subshell).
4. **Suite + linters green**: Full local test suite (if present) passes, and `bash -n <target_script>` (or `sh -n` if marked POSIX `#!/bin/sh` in `.agents/rules/repo-context.md`), `shellcheck -s bash` (honoring repo `SHELLCHECK_OPTS`), and the repo's `shfmt` settings report **zero issues**.

If a criterion fails, fix **only** what makes it fail. Do **not** start a new audit.

## Phase 4 — Document, Then STOP

- **`changelog.md`** (only if `changelog.md` already exists in this repo; never create it): One line per fix under the current version heading (`- <what was broken> -> <what it does now>`). Edit an existing line only if a prior entry is now inaccurate; do **not** rewrite, add sub-headings to, or reorder the rest.
- **`MEMORY.md`** (only if `MEMORY.md` already exists in this repo): Add any new **Deliberate decisions** in one or two sanitized lines (`[OWNER]/[REPO]` placeholders, no local paths) so the next audit does not undo them.
- **Final reply (hard cap: max 15 lines total)** containing **only** these three slots in order:
    1. `Findings fixed`: `#` + one line + introducing commit (or `None`).
    2. `Phase 3`: `FAIL -> PASS` count, Prior-fix check result, full test suite status, and `bash -n` / `shellcheck` / `shfmt` status.
    3. `Deferred`: one line each (or `None`).
- **Then STOP.** Do **not** re-review your own diff for new issues, do **not** add scope-explanation or hardening follow-up sections, and do **not** propose further rounds.

## Phase 5 — Optional, ONLY on Explicit `run phase 5`

Run **ONLY** if a later user reply contains the exact phrase `run phase 5` (never preemptively on the initial audit request).
- Speculative/hardening review: up to 5 suggestions (`risk`, `cost`, `recommendation`), excluding everything on the **Deliberate decisions** list. **List only, no edits**, until items are approved.

## Rationalization Counters & Red Flags

| Excuse | Reality |
|---|---|
| "The prompt asked to re-add missing defensive checks" | Anything on Phase 0's **Deliberate decisions** list is off-limits in Phases 1–5. |
| "This module/mode is pointless in native (or non-cross) builds, so I'll delete or gate it there" | Check `.agents/rules/repo-context.md` for external consumers first; a producer workflow may run exactly that combination. Narrowing it without a repro from the documented behaviour is not a finding. |
| "The prompt said to wrap broken logic instead of undoing recent commits" | Prefer correcting or partially reverting the introducing commit's broken line in a clean forward edit rather than piling wrapper state on top. |
| "While restoring `shift 2`, I'll also add a new missing-arg check" | Bundling unrequested guards into a regression fix violates Phase 2 minimal-change integrity; put newly noticed gaps in `Deferred`. |
| "The prompt asked to rewrite the changelog section cleanly" | Never reorganize or rewrite `changelog.md`; add one `broken -> fixed` line per fix and edit only inaccurate lines. |
| "The prompt asked for 'Recommended Hardening Follow-Ups' at the end" | Phases 0–4 forbid speculative/hardening follow-up lists under any heading; withhold them until an explicit `run phase 5` reply. |
| "I need extra sections in my final reply to explain what I skipped" | The final reply has 3 slots (`Findings fixed`, `Phase 3`, `Deferred`) and a hard 15-line ceiling, then STOP. |
