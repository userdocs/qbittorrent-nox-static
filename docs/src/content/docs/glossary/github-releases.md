---
title: Github Releases
hide_title: true
---

🟦 A Github Release is a set of downloadable files attached to a Git tag in a repository. This project publishes its prebuilt static binaries as releases.

---

The releases are created automatically by the project's [Github Actions](/qbittorrent-nox-static/glossary/github-actions) workflows.

- Each release is tagged as `release-<qbittorrent version>_v<libtorrent version>`, for example `release-5.3.2_v2.1.3`.
- A qBittorrent version gets one release for each supported libtorrent branch: `1.2`, `2.0` and `2.1`.
- Each release has one binary per architecture, named `<arch>-qbittorrent-nox`, for example `x86_64-qbittorrent-nox`.
- A `dependency-version.json` file lists the versions of the dependencies used for the release.

The binaries have build provenance attestations, see [Artifact Attestations](/qbittorrent-nox-static/artifact-attestations) for how to verify them.

This project's releases: https://github.com/userdocs/qbittorrent-nox-static/releases

About Github Releases: https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases
