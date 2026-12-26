---
title: Debian Crossbuild-Essentials
hide_title: true
---

🟦 The official Debian and Ubuntu cross compiler toolchain packages, used for cross building when a supported Debian based OS is the host.

---

A `crossbuild-essential-<arch>` package installs the `gcc` and `g++` cross compilers and the C library development files needed to build for another architecture, for example `crossbuild-essential-arm64`.

When you cross build on a supported Debian based host, by setting `qbt_cross_name`, the script installs the matching package for you. Binaries built this way are linked against [glibc](/qbittorrent-nox-static/glossary/glibc).

The targets you can use depend on which packages the release provides, so look at the links below to see what is available for each release.

- [Debian trixie crossbuild-essential toolchains](https://packages.debian.org/search?suite=trixie&searchon=names&keywords=crossbuild-essential)
- [Ubuntu resolute crossbuild-essential toolchains](https://packages.ubuntu.com/search?suite=resolute&searchon=names&keywords=crossbuild-essential)

:::note
On an Alpine host the script uses [Musl Cross Make](/qbittorrent-nox-static/glossary/musl-cross-make) toolchains instead.
:::
