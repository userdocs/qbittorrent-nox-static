# Shared Repository Guidelines

## Repository-Specific Context

- Always read [repo-context.md](.agents/rules/repo-context.md) (and `MEMORY.md` when present) before starting work. Every repository using these guidelines keeps its variant rules, script ownership, external development/test suites, and local `.editorconfig` / CI overrides in `.agents/rules/repo-context.md`.
- Follow [model-routing.md](.agents/rules/model-routing.md) for Claude Code and Gemini/Antigravity subagent routing, escalation, output discipline, and efficient use of available MCP tools.

## Process, Change Integrity & Modular Progression

- **Process discipline**: Read the target files, `.agents/rules/repo-context.md`, `MEMORY.md` (if present), and existing tests before editing. Follow workflow phases and checkpoints in order; stop at defined boundaries instead of expanding scope.
- **Direct communication & sanitization**: Focus strictly on the problem, solution, and verified outcome — no pandering, filler, or persona prose. Never include secrets, tokens, personal information, or local machine paths in tracked docs (`MEMORY.md`, `changelog.md`, comments); use `[OWNER]/[REPO]` placeholders when needed.
- **Integrity of changes**: Implement only what the prompt requests. Preserve existing public behaviour, deliberate prior decisions, and surrounding code; do not bundle unrequested refactors, defensive bloat, or single-use helpers. When fixing a recent regression, prefer correcting or partially reverting the introducing change at its root over layering workarounds on top.
- **Modular progression**: Advance multi-part changes in small, self-contained stages with clear boundaries, verifying each stage before starting the next so every step remains reviewable and working.
- **Verification before claims**: Never state that code, tests, or linters pass without running the commands in the current session and confirming exit codes and output directly.

## Bash Scripting

- Target Bash 4.x+ on Linux (Alpine, Debian/Ubuntu). Always use `#!/bin/bash` and `.bash` for new Bash scripts (unless `.agents/rules/repo-context.md` marks an upstream POSIX `#!/bin/sh` or legacy `.sh` script).
- Prefer `${BASH_SOURCE[0]}` over `$0` for script path and sourcing detection; always quote expansions (`"${var}"`); use `lowercase` for script-local variables and `UPPERCASE` only for exported environment/Docker variables.
- Use `printf '%s'` for literal strings and `printf '%b'` for escape sequences. **Never use `echo`.**
- Avoid global `set -euo pipefail`; check exit codes explicitly per command or function with actionable error messages, and prefer Bash built-ins over unnecessary external forks where readability holds.
- Comment non-obvious logic concisely and follow the [Google Shell Style Guide](https://google.github.io/styleguide/shellguide.html).
- Validate modified scripts via `bash tools/dev/verify.bash` (`bash -n`, `shellcheck -s bash` honoring repo `SHELLCHECK_OPTS`, and `shfmt` honoring repo `.editorconfig` and `SHFMT_OPTS`).
- Respect `.editorconfig` across all files (UTF-8, LF line endings, trimmed trailing whitespace, final newline, and file-type indentation rules).
- Consult [mywiki.wooledge.org](https://mywiki.wooledge.org) or [BashFAQ](https://mywiki.wooledge.org/BashFAQ) for Bash questions; cite verified links only.

## Script Bug Audits

- When asked to audit, bug-hunt, review, or verify a script against its intended behaviour, load and follow [SKILL.md](.agents/skills/script-audit/SKILL.md) strictly (Phases 0–4, then **STOP**; Phase 5 runs only on an explicit `run phase 5` reply).

## GitHub Workflows

- In reusable workflows, jobs that consume outputs from upstream jobs **must** list those producer jobs in `needs` to prevent null variables.
- Use current, pinned GitHub Actions versions and satisfy workflow security checks (`zizmor`).
- Track CLI-triggered workflow runs via `gh run list` and `gh run watch` (extracting the run ID from the run URL or `gh run list`, as `gh workflow run` does not return a bare numeric ID directly).

## Static Linking, Toolchains & Debugging

- Check `.agents/rules/repo-context.md` before changing static linking or LTO flags (`qbt-musl-cross-make` builds a fully static host toolchain with LTO/plugins disabled, whereas `musl-cross-make` keeps host libc dynamic so GCC, binutils, and `mold` can `dlopen` the LTO plugin).
- When linking static target binaries, pass `--static` (paired with `-static` where appropriate, or `-Wl,-static` / `--static` through GNU libtool) so POSIX threads and archives link statically. Set `LDFLAGS` only at final link time, **never** when building static libraries.
- Binutils `gold` is deprecated (`--enable-ld=default`, `--disable-gold`). Never pass `openssl -static` (disables threads, PIE, and PIC); use musl/Alpine `-static-pie` flags instead, and avoid glibc-only flags on musl targets.
- Debug static cross-compiled binaries with QEMU gdbstub: run `qemu -g <port> <binary>` (e.g., `qemu -g 1234 ./qbt-nox-static`), then attach from another terminal with `gdb ./qbt-nox-static` (`target remote :1234`).

---

**References:**
- [mywiki.wooledge.org](https://mywiki.wooledge.org)
- [BashFAQ](https://mywiki.wooledge.org/BashFAQ)
