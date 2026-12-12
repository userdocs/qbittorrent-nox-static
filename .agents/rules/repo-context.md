---
trigger: always_on
---

# Repository Context — `qbittorrent-nox-static` & `qbittorrent-nox-static-test`

`userdocs/qbittorrent-nox-static` (production releases and Astro Starlight `docs/` site) and `userdocs/qbittorrent-nox-static-test` (CI/staging mirror carrying `tests/unit_tests.bash`) share the same build scripts, quick installer, patch sets, workflows, and `.agents/` configuration. Other repositories using `AGENTS.md` carry their own `.agents/rules/repo-context.md` at this path.

## Purpose, Toolchain & Static Linking Rules

This project builds and distributes statically linked `qbittorrent-nox` binaries across Alpine (musl) and Debian/Ubuntu (native and cross-compiled) architectures:

- **Toolchain variant consumed (`userdocs/musl-cross-make`)**:
    - Uses `userdocs/musl-cross-make` (dynamic host libc with LTO plugin loading and `mold`), **not** the static no-LTO `qbt-musl-cross-make` variant.
    - Enable `mold` inside `qbt-nox-static.bash` via `qbt_linker_mold=yes`; pass `-fuse-ld=mold` when invoking the raw toolchain directly (`gold` is disabled).
    - Use `gcc-ar`, `gcc-nm`, and `gcc-ranlib` wrappers when LTO (`-flto`) is active to preserve archive symbol tables.
- **Static target linking**:
    - Pass both `-static` and `--static` when linking target static binaries so POSIX threads and libtool archives resolve cleanly.
    - Apply `LDFLAGS` only at final link time, never while creating static libraries.
    - Never pass `openssl -static` (disables threads, PIE, and PIC); use the script's musl/Alpine `-static-pie` flags.
    - For native host helper builds (`*_host_deps` when `qbt_with_qemu=no`), compile with `/usr/bin/gcc` + host LTO wrappers and scope `-I`/`-L` strictly to `${qbt_host_deps_path}/{include,lib}`, never target `${include_dir}`/`${lib_dir}`.
- **OS & architecture detection**:
    - Source `/etc/os-release` (`ID=alpine`, `ID=debian`, or `ID_LIKE` containing `debian`).
    - Query architecture via `apk --print-arch` on Alpine and `dpkg --print-architecture` on Debian-like systems (`armhf` maps to `armv7` on Debian/Ubuntu vs. `armv6` on Alpine).

## Scripts & Configuration Layout

- `qbt-nox-static.bash`: Primary static cross-build and native build script (`#!/bin/bash`, Bash 4.x+, associative-array module dependency graph, pure-Bash semver sorting, and `${BASH_SOURCE[0]}` guards allowing clean sourcing in unit tests without mutating caller `PWD`, `IFS`, or `LC_ALL`). Maintain its associative-array architecture; do not flatten or simplify it.
- `qbittorrent-nox-static.sh`: Legacy companion build script (`#!/bin/bash`) kept executable and lint-checked alongside `qbt-nox-static.bash`.
- `qi.bash`: Standalone quick installer (`#!/bin/bash`) handling Alpine/Debian OS and architecture detection, `curl`/`wget` transfer selection (`curl` preferred), SHA-256 verification, optional `gh attestation verify <INSTALL_PATH> --repo <REPO> 2> /dev/null`, explicit exit-code error handling, and `[INFO]`/`[WARNING]`/`[ERROR]`/`[SUCCESS]`/`[FAILURE]` `printf` helpers.
- `patches/`: Per-module and per-version patch trees (`patch` files, `Jamfile` overrides, and remote patch `url` pointers).
- `docs/` (present in `qbittorrent-nox-static`, git-ignored in `qbittorrent-nox-static-test`): Astro Starlight documentation site (use `https://mcp.docs.astro.build/mcp` when editing Astro/Starlight docs; imported MDX components must start with an uppercase letter).

## External Development & Test Suites

- **`qi.bash`**: Active standalone development and its dedicated unit/integration test suite (`test_qi.bash`) live at `https://github.com/userdocs/voding/tree/main/qbittorrent-nox-static` (complemented in-repo by `.github/workflows/qi-bash.yml`). Do not assume `qi.bash` lacks unit tests; consult or surface that upstream location when auditing or modifying `qi.bash`.

## Tests, Changelog, Memory, and CI Checks

- **Local unit test suite (`qbt-nox-static.bash`)**: `tests/unit_tests.bash` (`bash tests/unit_tests.bash` — offline, requires `git`, `jq`, and `patch`, run in `.github/workflows/ci-unit-tests.yml`). Every output assertion helper enforces the expected exit code in the same invocation.
- **Changelog**: `changelog.md` tracks per-release changes and bugfixes (latest version at top; preserve earlier version sections intact).
- **Project memory & audit log**: `MEMORY.md` records project state, non-obvious architectural constraints, and deliberate audit decisions. Read `MEMORY.md` before modifying code, update it after significant architectural changes or deliberate audit decisions, and sanitize all documentation (never write secrets, tokens, personal info, or local paths outside the workspace — use `[OWNER]/[REPO]` placeholders when needed).
- **CI lint & formatting (`.github/workflows/ci-checks.yml`, `.pre-commit-config.yaml`, `.editorconfig`)**:
    - `SHELLCHECK_OPTS`: `-e SC2034,SC1091` (pre-commit also enforces `--severity=warning`).
    - `SHFMT_OPTS`: `-ci -sr -i 0` in CI; format modified Bash scripts with `shfmt -s -bn -ci -sr -i 0` to satisfy both `sh-checker` and `.editorconfig` (`binary_next_line = true`, `switch_case_indent = true`, `space_redirects = true`, tab indentation).
    - `editorconfig-checker --exclude '^(docs/.*|patches/.*)$'`: UTF-8, LF line endings, final newline, trimmed trailing whitespace, tabs (width 4) for shell scripts, **4-space indentation** for `.md` files (`[**.md]`), and **2-space indentation** for `.yml`, `.yaml`, `.html`, and `.json` (`.json` omits final newline per `.editorconfig`).
