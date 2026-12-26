---
title: BuildJet for Github Actions
hide_title: true
---

🟦 BuildJet was a paid alternative to self-hosted runners that provided native arm runners and increased cores for faster build times. It [shut down on March 31st, 2026](https://buildjet.com/for-github-actions/blog/we-are-shutting-down).

---

Github now provides native arm64 runners, such as `ubuntu-24.04-arm`, which are free to use in public repositories. Most forks will not need a paid service.

[Github-hosted runners reference](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)

If you need more cores there are still paid services. [Depot](https://depot.dev/docs/github-actions/overview) is one that has arm runners, but its runners only work in repositories owned by a Github organization, not a personal account.
