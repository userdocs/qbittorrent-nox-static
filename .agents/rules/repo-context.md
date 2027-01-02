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

## Host Dependencies (`*_host_deps`) & `userdocs/qbt-host-deps`

The `icu_host_deps`, `qtbase_host_deps`, and `qttools_host_deps` modules exist so Qt6/ICU can be cross-built **without QEMU**. Cross-building ICU needs a host-native ICU build tree (`-with-cross-build`), and cross-building Qt6 needs host-native Qt tools (`moc`, `rcc`, `uic`, `lupdate`/`lrelease`) via `QT_HOST_PATH`. A native build never needs them, but they are still **built on a native host**: that is how the prebuilt packages are produced.

- **Producer workflow (`userdocs/qbt-host-deps`, `.github/workflows/ci-alpine-build.yml`)**: runs this repo's script in a **native** Alpine container (`qbt_cross_name` empty -> `default`) on x86_64 and aarch64 runners with `qbt_with_qemu=no`, `qbt_host_deps` unset (`no`), and a `qbt_skip_icu` `yes`/`no` matrix. It runs `bootstrap_deps`, then `-bs-a` (whose `_release_info` `qt6-dependency-version.json` sets the release tag), then **one module per invocation, by name**: `icu_host_deps` (only when `qbt_skip_icu=no`), `qtbase_host_deps`, and `qttools_host_deps`. It then archives `${qbt_build_dir}/host_deps` as `<host_arch>-host-deps.tar.xz` / `<host_arch>-icu-host-deps.tar.xz` (attested), and these are published as `latest` release assets that track the latest Qt release.
- **Three consumer modes (`_set_default_values`, `_multi_arch`, `_qbt_host_deps`)**:
    1. `qbt_with_qemu=yes` (default): all `*_host_deps` modules are deleted; cross builds run foreign-arch tools through `qemu-user`/`binfmt_misc`, and `multi_icu` omits `--host`.
    2. Cross + `qbt_with_qemu=no` + `qbt_host_deps=no`: `all` builds the `*_host_deps` modules locally, each before its target module (`icu_host_deps icu … qtbase_host_deps qtbase qttools_host_deps qttools`).
    3. Cross + `qbt_host_deps=yes`: the modules are deleted and `_qbt_host_deps` downloads the prebuilt asset from `qbt_host_deps_repo` (`-icu-` variant when `qbt_skip_icu=no`; x86_64/aarch64 hosts only). It stays in `file` mode, including under `-cd`.
    - Modes 2 and 3 set `qbt_use_host_deps=yes`, which gives `multi_icu=(--host=… -with-cross-build=${qbt_host_deps_path})` and `-D QT_HOST_PATH=${qbt_host_deps_path}`.
- **Invariants (do not "simplify" these away)**:
    - Native + `qbt_with_qemu=no` must accept the `*_host_deps` modules **passed by name** (this is the producer path). Native `all` skips them (`401553f`). Never gate host-deps availability on `qbt_cross_name == "default"` alone: that broke the producer in `6e6e5ac` (v2.2.7).
    - A positional `icu_host_deps` sets `qbt_skip_icu=no`; otherwise `qbt_with_qemu=no` + `qbt_skip_icu=yes` deletes `icu_host_deps`.
    - `*_host_deps` share their base module's source, version, patches, ICU `sub_dir`, and cleanup (`_download`, `_apply_patches`, `_set_icu_sub_dir`, and `_delete_function` strip `_host_deps`; `_download` restores the suffix when `qbt_with_qemu=no`). Host tools must match the target Qt version.
    - `*_host_deps` compile with host `/usr/bin/gcc` (empty `CHOST`) and install to `${qbt_host_deps_path}` (`${qbt_install_dir}/host_deps`). `_icu_host_deps` deliberately configures and builds out of tree in `${qbt_host_deps_path}` without `make install`, because `-with-cross-build` needs the ICU **build tree**.
    - Host compiler package changes (`build-base`/`build-essential` deletion, `make`/`patch`/`libc-dev` additions) apply only to cross builds.
- Any change to these code paths, the `host_deps` layout, or the asset names is a contract change with `userdocs/qbt-host-deps`: read its workflow before you change, delete, or call any of this "unused".

## External Development & Test Suites

- **`*_host_deps` producer**: `https://github.com/userdocs/qbt-host-deps` builds and releases the prebuilt host-deps packages by running `qbt-nox-static.bash` (or `qbittorrent-nox-static.sh`, via its `script_name` input) natively with `qbt_with_qemu=no` and each `*_host_deps` module named (see above). It is an external consumer of this script: its invocations are intended behaviour, even when no local test or CI job exercises them.

## Delegation

Repository-specific terms for the routing table in `.agents/rules/model-routing.md`:

- **Hard tasks**: compiler, linker and LTO flags (`_custom_flags`, static-link fixes), module dependency sorting and `_multi_arch`, the `*_host_deps` paths, and changes to `patches/`.
- **High-risk reviews**: the `*_host_deps` contract with `userdocs/qbt-host-deps`; anything that deletes or installs files (`-cd <dir> rm`, `_install_qbittorrent`); `qi.bash` downloads, SHA-256 and attestation verification; and workflow permissions, tokens or release steps.
- **Gates (`tools/dev/verify.conf.bash`)**: `syntax`, `shellcheck`, `shfmt`, `unit` (Ubuntu), `unit_alpine`, `qi` (Ubuntu) and `qi_alpine` run by default; the unit and `qi` gates need Docker. `smoke`, `live` and `live_patches` need network access and run only when named: use `smoke` after toolchain or build changes, `live` after version or URL resolution changes, and `live_patches` (`tests/live_patch_tests.bash`, also `.github/workflows/ci-live-patches.yml`) after changes to `patches/` or the patch functions. The unit and `qi` gates run as uid 1000, not root.
- Plans go in `.agents/plans/`, not `docs/`: `docs/` is the published site and is git-ignored in `qbittorrent-nox-static-test`.

## Tests, Changelog, Memory, and CI Checks

- **Local unit test suite (`qbt-nox-static.bash`)**: `tests/unit_tests.bash` (`bash tests/unit_tests.bash` — offline, requires `git`, `jq`, and `patch`, run in `.github/workflows/ci-unit-tests.yml`). Agents run it through `bash tools/dev/verify.bash unit unit_alpine`, which keeps the roughly 1,000 output lines out of context. Every output assertion helper enforces the expected exit code in the same invocation.
- **Local `qi.bash` test suite**: `qi.bash` is developed in this repository, and `tests/qi_tests.bash` (`bash tests/qi_tests.bash [name-filter]`) is its unit and integration suite. It is offline: the download, package manager and `gh` commands `qi.bash` calls are `PATH` shims, the other tools are the real ones on a restricted `PATH`, and `/etc/os-release` is redirected. It runs in the `qi-tests` jobs of `.github/workflows/ci-unit-tests.yml` and through `bash tools/dev/verify.bash qi qi_alpine`; `.github/workflows/qi-bash.yml` is the separate live install test across architectures. Its two lint tests skip when `shellcheck` or `shfmt` is missing. Update it with every `qi.bash` change.
- **Changelog**: `changelog.md` tracks per-release changes and bugfixes (latest version at top; preserve earlier version sections intact).
- **Project memory & audit log**: `MEMORY.md` records project state, non-obvious architectural constraints, and deliberate audit decisions. Read `MEMORY.md` before modifying code, update it after significant architectural changes or deliberate audit decisions, and sanitize all documentation (never write secrets, tokens, personal info, or local paths outside the workspace — use `[OWNER]/[REPO]` placeholders when needed).
- **Actions lockfile (`.github/workflows/actions.lock`)**: pins every action, including nested ones, to a commit, so `uses:` lines carry full version tags instead of SHAs. Never edit it by hand: after any `uses:` change run `gh actions-lock` (`gh extension install github/gh-actions-lock`) and commit `.github/workflows/`. The `lockfile-checker` job in `ci-checks.yml` fails when it is stale. It does not cover container images or downloaded binaries: those are pinned by version and SHA-256 in the workflow.
- **CI lint & formatting (`.github/workflows/ci-checks.yml`, `.pre-commit-config.yaml`, `.editorconfig`)**:
    - `SHELLCHECK_OPTS`: `-e SC2034,SC1091` (pre-commit also enforces `--severity=warning`).
    - `SHFMT_OPTS`: `-s -bn -ci -sr -i 0` in CI `sh-checker` (x86_64 runner), the pre-commit `shell-fmt` hook (with `-d`) and `tools/dev/verify.conf.bash`; format modified Bash scripts with `shfmt -s -bn -ci -sr -i 0`, which also matches `.editorconfig` (`binary_next_line = true`, `switch_case_indent = true`, `space_redirects = true`, tab indentation).
    - `editorconfig-checker --exclude '^(docs/.*|patches/.*)$'`: UTF-8, LF line endings, final newline, trimmed trailing whitespace, tabs (width 4) for shell scripts, **4-space indentation** for `.md` files (`[**.md]`), and **2-space indentation** for `.yml`, `.yaml`, `.html`, and `.json`.
