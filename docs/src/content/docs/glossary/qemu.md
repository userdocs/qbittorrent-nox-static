---
title: QEMU emulation
hide_title: true
---

🟦 QEMU is a generic and open source machine emulator and virtualizer. It's used when cross building so that binaries created for the target architecture can be run on the host.

---

Cross building `icu`, `qtbase` and `qttools` needs to run some tools during the build. For example, when cross compiling Qt6 they want you to have a host version built first and then use loads of special cmake settings.

The few binaries that are actually needed are not part of the final build, so by default they are built for the target and emulated as and when needed. With QEMU user mode emulation and `binfmt` installed on the host, the kernel runs these binaries through QEMU automatically and it works fine.

They need to be installed on the host and not inside the docker container. On a Debian based host:

```bash
sudo apt install qemu-user-static binfmt-support
```

The Github workflows do this using the [userdocs/actions/qemu](https://github.com/userdocs/actions/tree/main/qemu) action, which skips the install when the target matches the runner architecture.

Qt5 does not need to do this as `qmake` builds the tools for the host first.

Since script version `v2.2.2` emulation is the default but it is no longer the only option:

- `qbt_with_qemu=no` builds host versions of these modules first and uses them to cross build. This means longer build times as the modules are essentially built twice.
- `qbt_host_deps=yes` downloads prebuilt host versions from [qbt-host-deps](https://github.com/userdocs/qbt-host-deps) instead of building them locally.

QEMU user mode emulation docs: https://www.qemu.org/docs/master/user/main.html
