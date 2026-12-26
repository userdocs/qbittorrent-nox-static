---
title: Musl libc
hide_title: true
---

🟦 Musl (pronounced like mussel) is a lightweight C standard library for Linux and the C library used by Alpine Linux. The release binaries are statically linked against it.

---

Musl is an implementation of the C standard library built on top of the Linux system call API. It is lightweight, fast, simple and free, and it strives to be correct in the sense of standards conformance and safety.

Unlike [glibc](/qbittorrent-nox-static/glossary/glibc), musl is designed with static linking in mind. A binary that is statically linked against musl does not use the C library of the host at all, so the same binary runs on any Linux distro with a matching CPU architecture, no matter which C library or version that distro uses.

This is why Alpine is the default build host for the project's releases. When you use the build script on Alpine `ldd` will report:

```bash
statically linked
```

Website: https://musl.libc.org/

Wiki: https://wiki.musl-libc.org/
