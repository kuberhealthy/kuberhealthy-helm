# v1.2.1

This patch fixes two Helm rendering errors in the Kuberhealthy Deployment.

- Multiple `imagePullSecrets` entries now render as separate list items, so Pods can use all configured registry credentials.
- `deployment.command` now renders each entry as a separate string, preserving the executable and arguments in multi-entry overrides.

Both fixes are included in [PR #11](https://github.com/kuberhealthy/kuberhealthy-helm/pull/11).

## Upgrade notes

Existing values files can be reused. Keep `imagePullSecrets` as a list of objects with a `name` field and `deployment.command` as a list of strings. The chart still defaults to the Kuberhealthy v3.0.5 application image.

Apply chart version `1.2.1` with the values you use for your current release.

```sh
helm repo update kuberhealthy
helm upgrade kuberhealthy kuberhealthy/kuberhealthy \
  --namespace kuberhealthy --version 1.2.1 -f values.yaml
```
