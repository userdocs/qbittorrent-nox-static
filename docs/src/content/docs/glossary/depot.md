---
title: Depot for Github Actions
hide_title: true
---

🟦 A paid service that provides hosted runners for Github Actions, with native Arm runners as well as increased cores and memory for faster build times.

---

[Depot](https://depot.dev) is a hosted build infrastructure service. Its products include Github Actions runners, remote container builds, a build cache and a container registry.

If you really need a faster way to build you should consider this integration for your Github workflows. Hosting and maintaining your own runners is a complicated option where this is not.

Once a Github organization is connected to Depot, a job is moved to a Depot runner by changing its `runs-on` label:

```yaml
jobs:
  build:
    # runs-on: ubuntu-24.04
    runs-on: depot-ubuntu-24.04
```

Summary:

- Linux runners for Intel `x86_64` and native Arm `aarch64`, for example `depot-ubuntu-24.04` and `depot-ubuntu-24.04-arm`. Windows and macOS runners are also available.
- A size suffix selects a larger runner, from 2 up to 64 vCPUs. For example, `depot-ubuntu-24.04-arm-8` is an 8 vCPU Arm runner.
- Each job runs on a fresh single tenant instance that is destroyed when the job finishes.
- Usage is tracked per second with no one minute minimum per job.

:::note
Depot is a paid service with a 7 day free trial. The plans include a monthly allowance of build minutes, which larger runners use up faster. The runners only work with repositories owned by a Github organization, not a personal account.
:::

Github Actions runners: https://depot.dev/products/github-actions

Runner types and labels: https://depot.dev/docs/github-actions/runner-types

Pricing: https://depot.dev/pricing
