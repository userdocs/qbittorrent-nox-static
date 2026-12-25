# Repository & Cross-Project Instructions

## Repository-Specific Context

- Always read [repo-context.md](../.agents/rules/repo-context.md) (and [MEMORY.md](../MEMORY.md) when present) first for repository-specific architecture, script ownership, external development/test repositories, and CI lint overrides.
- Canonical shared guidelines live in [AGENTS.md](../AGENTS.md), and cross-tool model routing, orchestration, and MCP efficiency rules live in [model-routing.md](../.agents/rules/model-routing.md).
- When asked to audit a script against its intended behaviour (or via `/audit`), follow [SKILL.md](../.agents/skills/script-audit/SKILL.md) strictly (Phases 0–4, then **STOP**; run Phase 5 only on an explicit `run phase 5` reply).

## Process, Change Integrity & Modular Progression

- Read the relevant files, `.agents/rules/repo-context.md`, `MEMORY.md`, and tests before editing; follow requested phases in order and stop at defined gates.
- Keep communication direct and technical (no pandering or persona prose), and sanitize all tracked docs (`[OWNER]/[REPO]` placeholders, no secrets or local machine paths).
- Scope edits strictly to the prompt: preserve public behaviour and deliberate prior decisions, avoid unrequested refactors or single-use helpers, and prefer correcting/reverting recent regressions at their root over adding workarounds.
- Work in small, modular stages and verify every claim with fresh command execution and exit-code checks.

## Bash Scripting

- Target Bash 4.x+ on Linux (Alpine, Debian/Ubuntu). Use `#!/bin/bash` and `.bash` for Bash scripts (unless `.agents/rules/repo-context.md` notes a legacy `.sh` or POSIX `#!/bin/sh` file).
- Prefer `${BASH_SOURCE[0]}` over `$0`; quote expansions (`"${var}"`); use `lowercase` for script-local variables and `UPPERCASE` only for exported environment/Docker variables.
- Use `printf '%s'` for literal strings and `printf '%b'` for escape sequences. **Never use `echo`.**
- Avoid global `set -euo pipefail`; check exit codes explicitly per function/command and return actionable error messages.
- Validate modified scripts via `bash tools/dev/verify.bash` (`bash -n`, `shellcheck -s bash` honoring `SHELLCHECK_OPTS="-e SC2034,SC1091"`, and `shfmt -s -bn -ci -sr -i 0` matching `.editorconfig` and `SHFMT_OPTS="-ci -sr -i 0"`).
- Respect `.editorconfig` across all files (UTF-8, LF line endings, final newline, tabs width 4 for shell scripts, 4 spaces for `.md`, 2 spaces for `.yml`/`.yaml`/`.html`/`.json`).
- Consult [mywiki.wooledge.org](https://mywiki.wooledge.org) or [BashFAQ](https://mywiki.wooledge.org/BashFAQ) for Bash idioms; cite verified links only.

## GitHub Workflows

- In reusable workflows, jobs that consume outputs from upstream jobs **must** declare those producer jobs in `needs`.
- Use current, pinned GitHub Actions versions and preserve `zizmor` security compliance.
- Track CLI-dispatched workflow runs via `gh run list` and `gh run watch`.

## Static Linking, Toolchain & Scripts

- This repository consumes `userdocs/musl-cross-make` (dynamic host libc with LTO plugin loading and `mold`): use `qbt_linker_mold=yes` in `qbt-nox-static.bash` (or `-fuse-ld=mold` directly), `gcc-ar`/`gcc-nm`/`gcc-ranlib` LTO wrappers, and both `-static` and `--static` when linking target static binaries (`LDFLAGS` at final link time only; never `openssl -static`).
- OS/arch detection (`qbt-nox-static.bash` & `qi.bash`): `source /etc/os-release` (`alpine`, `debian`, or `ID_LIKE` containing `debian`), `apk --print-arch` on Alpine, `dpkg --print-architecture` on Debian-like (`armhf` = `armv7` on Debian vs. `armv6` on Alpine).
- Test suites: run `bash tests/unit_tests.bash` for `qbt-nox-static.bash`; external `qi.bash` tests live at `https://github.com/userdocs/voding/tree/main/qbittorrent-nox-static`.
- QEMU debugging: `qemu -g <port> <binary>` (e.g., `qemu -g 1234 ./qbt-nox-static`), then attach with `gdb ./qbt-nox-static` (`target remote :1234`).

---

**References:**
- [mywiki.wooledge.org](https://mywiki.wooledge.org)
- [BashFAQ](https://mywiki.wooledge.org/BashFAQ)
