---
title: Bash Shell
hide_title: true
---

🟦 Bash is the GNU Project's shell, the Bourne Again SHell. It is the shell the build script is written in and it must be installed on the host to run it.

---

A shell is a command interpreter. It lets you give commands to your operating system interactively or run a batch of commands from a script. Bash is an `sh` compatible shell that adds many features on top of the POSIX standard.

`qbt-nox-static.bash` is a Bash script and not a POSIX `sh` script. It relies on features like associative arrays, so it needs Bash 4 or newer and it will not run with `sh`, `dash` or BusyBox `ash`.

- Debian and Ubuntu come with Bash installed.
- Alpine does not, it uses BusyBox `ash` by default, so Bash needs to be installed first.

```bash
apk add bash
```

Website:

- https://www.gnu.org/software/bash/

Guides:

- https://mywiki.wooledge.org/BashGuide
- https://www.gnu.org/software/bash/manual/bash.html
