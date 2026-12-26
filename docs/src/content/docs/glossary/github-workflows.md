---
title: Github Workflows
hide_title: true
---

🟦 A workflow is an automated process defined by a YAML file in a repository's `.github/workflows` directory. It runs one or more jobs when triggered by an event, manually or on a schedule.

---

A repository can have many workflows, each doing a different set of tasks. For example, one workflow can test pull requests while another builds and publishes a release.

In a nutshell, a workflow is a special `yaml` syntax that defines jobs to run on what are called runners, like `ubuntu-26.04-arm`. Each job is a list of steps that run actions or shell commands until the job is complete.

This project uses workflows to build and release the static binaries. They are reusable workflows that are called by one main workflow:

```
ci-main-reusable-caller
├─ ci-debian-build
├─ ci-alpine-build
├─ ci-alpine-release
└─ ci-auto-rerun-failed-jobs
```

This project's [Github Actions](/qbittorrent-nox-static/github-actions) page shows each of them.

Runs of the main workflow: [ci-main-reusable-caller.yml](https://github.com/userdocs/qbittorrent-nox-static/actions/workflows/ci-main-reusable-caller.yml)

The workflow files: https://github.com/userdocs/qbittorrent-nox-static/tree/master/.github/workflows

If you would like to know more about creating workflows you should read the excellent Github docs.

https://docs.github.com/en/actions/get-started/understand-github-actions

https://docs.github.com/en/actions/concepts/workflows-and-actions/workflows
