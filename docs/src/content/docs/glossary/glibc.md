---
title: Glibc
hide_title: true
---

🟦 The GNU C Library is the standard C library on most Linux distributions, including Debian and Ubuntu. Binaries built on a Debian based host are statically linked against it.

---

A C library provides the core functions that almost every program on the system uses, such as `open`, `read`, `write`, `malloc`, `printf`, `getaddrinfo` and `pthread_create`.

When you use the build script on Debian or Ubuntu the `qbittorrent-nox` binary is statically linked against glibc and `ldd` will report:

```bash
not a dynamic executable
```

:::note
glibc is not designed to be fully statically linked. Some functions, like the name lookups done by `getaddrinfo`, can still try to load shared libraries from the host at runtime. This is why the release binaries are built on Alpine using [musl libc](/qbittorrent-nox-static/glossary/muslc), which is designed for static linking.
:::

https://www.gnu.org/software/libc/
