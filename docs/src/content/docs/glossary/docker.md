---
title: Docker
hide_title: true
---

🟦 Docker runs applications in isolated containers. It lets you run the build script in a clean, supported OS image without installing anything else on your host.

---

A container is started from an image, such as `alpine:edge`, `debian:latest` or `ubuntu:latest`, and is thrown away when you are done. This makes it a good fit for the build script:

- The host can be any OS that runs Docker, including Windows and macOS.
- The build dependencies are installed in the container and not on your host.
- A host directory is mounted into the container, so the finished binary is left on the host.

For example, this starts an Alpine container with `~/qbt` on the host mounted as the working directory:

```bash
docker run -it -w /root -p 8080:8080 -v ~/qbt:/root alpine:edge /bin/ash -c 'apk update && apk add bash curl && bash'
```

The [Script Installation](/qbittorrent-nox-static/script-installation) page has the commands for each supported OS.

On Linux you install Docker Engine. On Windows and macOS you use [Docker Desktop](/qbittorrent-nox-static/glossary/docker-desktop).

[Docker Engine installation docs](https://docs.docker.com/engine/install/)
