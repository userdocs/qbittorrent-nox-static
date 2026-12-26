---
title: Musl Cross Make
hide_title: true
---

🟦 Custom musl cross build toolchains based on [musl-cross-make](https://github.com/richfelker/musl-cross-make), used for cross building when Alpine is the host.

---

The main musl cross make is located here https://github.com/richfelker/musl-cross-make and the toolchains used here are derived from this.

When you cross build on an Alpine host, by setting `qbt_cross_name`, the script downloads a prebuilt toolchain for the target from one of these two projects. Both provide toolchains for `x86_64` and `aarch64` hosts.

- [qbt-musl-cross-make](https://github.com/userdocs/qbt-musl-cross-make) is the script default.
- [musl-cross-make](https://github.com/userdocs/musl-cross-make) is the toolchain to use for cross builds with LTO and is the one the project's release workflow uses.

You choose between them with the `qbt_mcm_url` setting and you can pin a specific toolchain release with `qbt_mcm_tag`.

```bash
export qbt_mcm_url="userdocs/musl-cross-make"
```

Summary of `qbt-musl-cross-make`:

- It uses current build dependencies of `gcc` and `binutils`.
- It is optimized by build flags for the toolchain and target.
- It is focused on only `cc` and `c++`, making for smaller toolchains.
- It stays in sync with upstream Alpine target architecture profiles.
- It builds `static-pie` binaries.
- It provides prebuilt releases and docker images.

The build process is fully automated via [Github Actions](https://github.com/userdocs/qbt-musl-cross-make/actions/workflows/ci-main-reusable-caller.yml).

Releases: https://github.com/userdocs/qbt-musl-cross-make/releases

Docker images: https://github.com/userdocs/qbt-musl-cross-make/pkgs/container/qbt-musl-cross-make

:::note
These are the toolchains used by this project to build static binaries on the Alpine host, which is the default setup for the Github releases. On a Debian based host the script uses [Crossbuild Essentials](/qbittorrent-nox-static/glossary/crossbuild-essentials) instead.
:::
