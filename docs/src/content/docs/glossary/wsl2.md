---
title: WSL2
hide_title: true
---

🟦 The Windows Subsystem for Linux (WSL) lets you install a Linux distribution, such as Debian or Ubuntu, and use it directly on Windows without a traditional virtual machine or dual boot setup.

---

WSL2 is the current version and it runs a real Linux kernel, so Linux applications, utilities and Bash command line tools work unmodified. This makes it the way to get a Linux environment for the build script on Windows.

There are three ways to use the build script with it:

- ✅ Using Docker via [Docker Desktop](/qbittorrent-nox-static/glossary/docker-desktop) and its WSL integration, which is the recommended method.
- ✅ Using Docker installed inside the WSL2 distro, which is the alternative recommendation.
- ❌ Running the script directly in a Debian or Ubuntu WSL2 distro, which works but is not recommended.

To install it, run this command in an administrator [PowerShell](/qbittorrent-nox-static/glossary/powershell) and then restart:

```powershell
wsl --install
```

https://learn.microsoft.com/en-us/windows/wsl/install
