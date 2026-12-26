# Project Memory: qbittorrent-nox-static

This file serves as a persistent context log for AI assistants to understand the current state, recent decisions, and technical constraints of the repository.

## Project State
- **Focus**: Building and distributing high-performance, statically linked `qbittorrent-nox` binaries.
- **Current Milestone**: Unified `.agents/` + `AGENTS.md` architecture with bounded Phase 0–5 script auditing and LTO/`mold` toolchain optimization.

## Key Technical Decisions
- **Toolchain**: Using `[OWNER]/musl-cross-make` which is dynamically linked and designed for LTO and the `mold` linker.
- **Static Linking**: Always use both `-static` and `--static` to ensure all dependencies (including POSIX threads) are correctly captured.
- **Linker Logic**:
    - Build Script (`qbt-nox-static.bash`) uses `qbt_linker_mold=yes` to handle flag generation.
    - Raw Toolchain requires `-fuse-ld=mold`.
- **Mindset**: "C-like" development—prioritize stability, explicit error handling, modular progression, and minimal external dependencies.

## Deliberate Decisions
- **Removed speculative/redundant audit guards (`2871d59`)**: Do not re-add checks that re-validate invariants proven upstream or reject inputs `git`/`curl` already reject (extra `_git` ref character rules beyond leading `-`, whitespace/control chars, and globs/`\`, archive MIME/file-type checks, `"name"`-mode `.`/`-*` filters, `qbt_mcm_*`/`qbt_host_deps_repo` repo validation, remote patch recursion depth caps, `_nproc` validation, or idempotency guards on freshly extracted `_boost`/`_qtbase` trees).
- **QEMU cross-build `multi_icu` omits `--host` (`qbt_with_qemu=yes`, `qbt_host_deps=no`)**: Keep `multi_icu` unset unless `qbt_use_host_deps=yes`, because ICU `./configure` aborts on `--host` without `-with-cross-build` and relies on `qemu-user` (`binfmt_misc`) when `qbt_with_qemu=yes`.
- **`*_host_deps` are built natively on purpose (`401553f`)**: `[OWNER]/qbt-host-deps` produces the prebuilt `<host_arch>[-icu]-host-deps.tar.xz` packages by running this script natively (`qbt_cross_name=default`) with `qbt_with_qemu=no`, one named module per run (`icu_host_deps`, `qtbase_host_deps`, `qttools_host_deps`). Native runs must keep any `*_host_deps` module passed by name; native `all` skips them. Do not delete them on `qbt_cross_name == "default"` alone, and do not treat a native host-deps build as invalid or unused. Full contract: `.agents/rules/repo-context.md` (Host Dependencies section).
- **No `patch --dry-run` pre-check in `_apply_patch` (2026-12-26)**: it tests every hunk against the unpatched tree, so it rejects a series that changes the same lines twice (multi-commit PR patches such as `patches/qbittorrent/5.3.1`). A failed patch exits the build and the next run extracts or clones a clean tree. Do not re-add it.
- **2026-12-26 audit fixes that must stay**: `-p` never sets `http.sslVerify=false`; `_get_archive_dir_name` does not `_validate_path` its script-built archive path (`-b ../build`); `.qbt_env` reaches the cache only when a module is downloaded (`-cd <dir> bs` alone copies nothing); the cached-repo `bs` update fetches from `github_url`, not `origin`; a pinned Qt6 minor uses git sources when workflow files are off; the `17` C++ ceiling covers qBittorrent `4.5.x` and older only.
- **Cross toolchain source tracking (2026-12-26)**: `_multi_arch` records the download URL in `<archive>.url` and in `.active-toolchain-info`, so a changed `qbt_mcm_url`/`qbt_mcm_tag` downloads and extracts again. An archive with no `.url` file (hand-placed, or from an older script) is deliberately never replaced without `-bs-ma`/`-bs-a`.
- **qmake/Qt5 path and patch tree (2026-12-26)**: the generated `libtorrent-rasterbar.pc` carries `-DTORRENT_NO_DEPRECATE` and no `-l:libboost_system.a`; `_qtbase` leaves the `linux-g++` mkspec alone under `-si`; `patches/qtbase/6.7.2` was a misfiled qttools patch and must not be restored. The `qi.bash` jq-less sed fix must also be ported to its upstream repository.
- **Test and CI rules (2026-12-26)**: `load_counts` fails when a test subshell exits before `save_counts`, so never call `save_counts` outside the end of a block; CLI rejection tests assert the guard's own message because the script exits `1` later in the test container anyway; section 18 fails when `qbittorrent-nox-static.sh` is not regenerated from `qbt-nox-static.bash`; the local unit gates run as uid `1000`; `qi-bash.yml` fails on `No SHA256 digests found` or `Binary test failed` and keeps a read-only token.
- **Shipped patch urls must be fetchable (2026-12-26)**: `tests/live_patch_tests.bash` applies every `patches/<module>/<version>` to its upstream source and fails on an unreachable `url`. It must download the archive the script itself selects (release tarballs for libtorrent and openssl, which hold fewer files than tag archives or the `qbt-workflow-files` copies CI builds from). `codereview.qt-project.org` returns `403` to automated clients, so Qt patch urls point at the `github.com/qt/<repo>` mirror; do not add a `url` beside a `patch` that holds the same change.

## Recent Changes (2026-12-25)
- **Unified Claude + Gemini/Antigravity routing & MCP rules**: Ported the `aiai` tooling updates from `[OWNER]/musl-cross-make`: updated `.agents/rules/model-routing.md` (`trigger: always_on`, Claude Code + Gemini/Antigravity routing/escalation tiers, role contracts, parallelism/context hygiene, and MCP tooling efficiency), added `GEMINI.md`, and wired `model-routing.md` and `bash tools/dev/verify.bash` references into `AGENTS.md` and `.github/copilot-instructions.md`.

## Recent Changes (2026-12-19)
- **Model routing and delegation template**: `.agents/rules/model-routing.md`, `.claude/agents/{Explore,implementer,reviewer}.md`, `.claude/settings.json` and `tools/dev/verify.bash` are shared and must stay identical in every repository; `tools/dev/verify.conf.bash` and the `repo-context.md` "Delegation" section are per-repository. Reuse is by copying: there is deliberately no sync script or generator. `implementer` replaces `.claude/agents/bash-expert.md`, which the 2026-12-05 entry lists as retired but was still tracked.
- **Unit gates keep container networking**: do not add `--network=none`. The suite passes without it but waits on retries (about 100s instead of 15s on Alpine).

## Recent Changes (2026-12-12)
- **v2.2.7 host-deps regression (`6e6e5ac` -> fixed in `401553f`)**: An audit added `qbt_cross_name == "default"` to the `*_host_deps` deletion condition in `_set_default_values`. It assumed host deps are only meaningful for cross builds and missed that `[OWNER]/qbt-host-deps` builds them natively, so every `qbt-host-deps` build was blocked. `401553f` restores named native `*_host_deps` modules (covered by `tests/unit_tests.bash` section 3 and section 7 assertions). A review of the rest of `6e6e5ac` found no other host-deps blocker. The `_custom_flags` host isolation, the `_apply_patches` `_host_deps` stripping (host Qt now receives the base `qttools` no-gui `linguist` patch), and the cross-only host compiler package scoping are intended.

## Recent Changes (2026-12-06)
- **Three-Tier Verification Expansion** (`tests/unit_tests.bash`, `tests/live_sdu_tests.bash`, `tests/smoke_build_tests.bash`, `.github/workflows/ci-unit-tests.yml`, `.github/workflows/ci-live-sdu.yml`, `.github/workflows/ci-smoke-build.yml`):
    - Expanded offline `tests/unit_tests.bash` to 975 assertions (Ubuntu) / 974 assertions (`alpine:edge` BusyBox without `coreutils`), adding `_check_dependencies install_test`, `ctest` PTY, `qbt_qt_tag`/`qbt_patches_url` env auto-injection, and `-cd <dir> bs` -> cached build -> `.qbt_env` drift -> `rm` lifecycle coverage, plus a parallel Alpine BusyBox CI job in `ci-unit-tests.yml`.
    - Added `tests/live_sdu_tests.bash` (`ci-live-sdu.yml`, path-scoped + weekly cron `17 6 * * 1`) verifying live `qbt-nox-static.bash -sdu` tag/version maps across `ubuntu:resolute` (11 modules incl. `glibc`) and `alpine:edge` (`install_test -sdu`, 10 modules) and probing all 37 unique upstream, `qbt-workflow-files`, toolchain, and `qbt-host-deps` URLs (`136` assertions).
    - Added `tests/smoke_build_tests.bash` (`ci-smoke-build.yml`, 2-job `alpine`/`ubuntu` matrix) exercising real `bootstrap_deps`, `-bs-a`, `-cd` cache consumption, native `-si` `zlib`, and cross `-ma` `zlib` + `zlib-ng` builds (`mold` + `-flto` + `gcc-ar` + CMake/Ninja/Graphviz), verifying target ELF `Machine:` headers, `.gnu.lto_` sections, and dependency graph PNG output (`32` assertions).

## Recent Changes (2026-12-05)
- **Unified `.agents/` & `AGENTS.md` Configuration**:
    - Aligned AI/agent customization layout with `[OWNER]/qbt-musl-cross-make`: canonical shared rules in `AGENTS.md`, repository-specific rules (`trigger: always_on`) in `.agents/rules/repo-context.md`, thin `@`-import wrapper in `CLAUDE.md`, streamlined `.github/copilot-instructions.md`, and `/audit` entrypoints in `.claude/commands/audit.md` and `.github/prompts/audit.prompt.md`.
    - Added `.agents/skills/script-audit/SKILL.md` enforcing the bounded Phase 0–4 + gated Phase 5 script bug-audit workflow (`<base_ref>` git history triage into Prior fixes / Deliberate decisions / Changed since baseline, ranked Critical/High table with `Introduced by`, revert-first minimal fixes, `Pre-session: FAIL -> Fix: PASS` + Prior-fix verification, 1-line `changelog.md` + `MEMORY.md` deliberate-decision updates, and a hard <=15-line closing reply).
    - Retired legacy `.cursorrules` and `.claude/agents/bash-expert.md`.

## Recent Changes (2026-11-28)
- **Security & reliability audit, released in v2.2.7** (`qbt-nox-static.bash`, `tests/unit_tests.bash`, `changelog.md`; the `changelog.md` v2.2.6 entry is the separate 15/11/2026 libtorrent `RC_1_2` patch release):
    - Added `[[ ${BASH_SOURCE[0]} == "${0}" ]]` guards around all four top-level execution blocks and isolated `get_os_info` in a `set +u` subshell so `qbt-nox-static.bash` can be sourced and double-sourced under `bash -ec` / `bash -eu` without mutating `PWD`, `IFS`, or `LC_ALL`.
    - Hardened `_install_qbittorrent` (refusing a symlinked/non-regular destination binary so `cp -f` under `sudo` cannot write through it), `_check_dependencies` (requiring `Status: install ok installed` from `dpkg -s` so removed `deinstall ok config-files` packages are not treated as installed), `_write_qbt_env_template` (pure-Bash serialization escaping `\`, `"`, `$`, `` ` `` so values incl. newlines round-trip), `_download_file` and `_multi_arch` (`.tmp` staging preserving prior cached archives on download failure), `-cd <dir> rm` (handling read-only cached subtrees and checking `rm -rf` exit status), `_apply_patches bootstrap` (preserving `qbt_modules_install[all]` so `-bs-p all` and `-bs-a all` succeed), `_validate_github_repo`, segment-exact `_validate_path`, `_git -t` (`\` wildmatch escape rejection), and non-interactive `patch --batch --forward` (its `--dry-run` pre-check was removed on 2026-12-26, see Deliberate Decisions).
- **Unit tests**: `bash tests/unit_tests.bash` (offline, 1016 assertions across 19 sections on Ubuntu / 1015 on minimal Alpine BusyBox; section 19 covers the `qi.bash` jq-less digest lookup, ~15 s; needs `git`, `jq`, `patch`). Sources `qbt-nox-static.bash` directly via its `${BASH_SOURCE[0]}` guard (`declare -gA` maps allow sourcing inside functions), enforces expected exit codes inside every output assertion helper (`assert_pass_eq`, `assert_contains`, `assert_not_contains`, `assert_match`, `assert_fail_contains`, `assert_fail_not_contains`), and runs with `set -o pipefail` (so `_get_archive_dir_name` does not rely on `tar tf | awk '...exit'` SIGPIPE pipeline status).
- **Regression guards** cover: unprivileged builds when all deps are present, `dpkg` `deinstall ok config-files` rejection, `_install_qbittorrent` symlink-overwrite refusal and relative `install custom` privilege scoping, escaped `-bs-ef` `.qbt_env` round-trips, `_get_archive_dir_name` under `pipefail`, cached archives/repos surviving failed downloads, patches, and advancing shallow branches, non-interactive failed patches (no prompt, no `.rej`/`.orig`), chained and mixed `*.patch`/`*.diff` series, `-bs-p all`, and `bash -ec` double-sourcing.

## Technical Notes From The Audit
- `_semantic_version` strips tag prefixes (`release-`, `boost-`, `openssl-`, `libtorrent-`, `libtorrent_`, `glibc-`) and matches `^([0-9]+([._-][0-9]+)*)` in pure Bash so dash-delimited prereleases (`release-77-1-rc1`, `boost-2.1.0.beta1`) rank below final releases.
- `-cd <dir> rm` resolves paths via `_resolve_path` and refuses `$HOME`, `$PWD`, the script directory, any ancestor directory of those three, `/`, `.`/`..`, and existing regular files; success exits `0`.
- `_install_qbittorrent custom` resolves nested non-existent targets via `_resolve_path` and only uses privileges for absolute paths resolving outside `$LOCAL_USER_HOME`; relative paths stay user-owned; `..` path segments are rejected.
- `*_host_deps` builds (`qbt_with_qemu=no`, native producer runs or local cross runs) must use `/usr/bin/gcc` + host LTO wrappers and scope `-I`/`-L` to `${qbt_host_deps_path}/{include,lib}` rather than target `${include_dir}`/`${lib_dir}`.
- Git proxy: only `http.proxy` and `http.<url>.proxy` exist; `https.proxy` is not a git key.
- CI lint is `shellcheck -e SC2034,SC1091` plus `shfmt -s -bn -ci -sr -i 0` (the local gate and pre-commit add `--severity=warning`); optional checks such as SC2250 are not enforced. Debian/Ubuntu fixes (`-B${lib_dir}`, no `-fno-plt` for glibc) are validated by the 24-job Debian build matrix, not by the unit tests.

## Recent Changes (2026-04-25)
- **Linker Clarifications**: Documented that `gold` is disabled in the toolchain and that `mold` requires explicit activation via `qbt_linker_mold=yes` (script) or `-fuse-ld=mold` (raw toolchain).

## Known Gotchas & Constraints
- **I/O**: Never use `echo`; always use `printf '%s'` or `printf '%b'`.
- **Variables**: Lowercase for script-local logic; UPPERCASE for exported ENV/Docker settings.
- **Arch Mapping**: `armhf` is `armv7` on Debian/Ubuntu but `armv6` on Alpine.
- **OS Detection**: Must `source /etc/os-release` and check `ID` or `ID_LIKE`.
- **LTO Wrappers**: For LTO, use `gcc-ar`, `gcc-nm`, and `gcc-ranlib` to ensure symbol table integrity.
- **Privacy**: Use `[OWNER]/[REPO]` placeholders in documentation to prevent leaking specific paths.
- **Pre-commit exec bit (Windows)**: New scripts are staged as `100644` (`core.fileMode=false`), so `check-shebang-scripts-are-executable` fails until they get `git add --chmod=+x`. The local `make-scripts-executable` (root scripts) and `make-tests-executable` (`tests/*.bash` and `tools/dev/*.bash`, staged filenames only) hooks in `.pre-commit-config.yaml` do this and must stay ahead of the shebang check. New script locations need a matching hook.
- **Pre-commit `shell-fmt`**: Its `args` replace the hook's `-w -l`, so they must include `-d` or the hook cannot fail. Hook, CI `sh-checker` and `verify.conf.bash` all use `-s -bn -ci -sr -i 0`. `sh-checker` must stay on an x86_64 runner: the action ships amd64 binaries and lints nothing on arm.
- **Boost >= 1.93 + libtorrent 2.1 (cmake)**: Boost.JSON header-only (`BOOST_JSON_HEADER_ONLY`, `webtorrent` defaults ON) now calls the compiled `boost::charconv::to_chars`, but `_boost()` only stages Boost headers. `patches/libtorrent/2.1.3/patch` compiles `libs/charconv/src/{from,to}_chars.cpp` into `torrent-rasterbar` (guarded by Boost >= 1.93). Patch dirs are keyed by exact tag/branch, so `RC_2_1` and later tags need their own copy. The qmake/b2 flow is untested.
- **Patch files**: Keep them well-formed unified diffs. `_apply_patch` hides `git apply --check` failures and falls back to `patch -p1`, and `_process_local_patches` concatenates `patch` + `url` + `*.patch|*.diff`, so a malformed hunk breaks any later merge. Validate with `git apply --check`.

## Pending Tasks
- [ ] Monitor CI performance with LTO and mold enabled.
- [ ] Verify `qi.bash` installer behavior on all supported architectures.
- [ ] When arvidn/libtorrent#9340 is fixed, re-check `patches/libtorrent/2.1.3/patch` before dropping it: a fix that links a compiled `Boost::charconv` (`find_public_dependency` is REQUIRED and is re-run by qBittorrent through the installed config) fails at configure on the header-only Boost staging, so then build Charconv in `_boost()` or carry a re-based patch. Until then copy it to `patches/libtorrent/RC_2_1/` or the next 2.1.x tag if needed.
