# Kuberhealthy Helm Chart

This repository contains the Kuberhealthy Helm chart. The chart was extracted
from `kuberhealthy/kuberhealthy/deploy/helm/kuberhealthy` so chart releases can
use independent version tags.

## Install From The Helm Repository

```sh
helm repo add kuberhealthy https://raw.githubusercontent.com/kuberhealthy/kuberhealthy-helm/main
helm repo update
helm install kuberhealthy kuberhealthy/kuberhealthy \
  -n kuberhealthy \
  --create-namespace
```

## Upgrade From The Helm Repository

```sh
helm repo add kuberhealthy https://raw.githubusercontent.com/kuberhealthy/kuberhealthy-helm/main
helm repo update
helm upgrade kuberhealthy kuberhealthy/kuberhealthy \
  -n kuberhealthy
```

## Install From Source

```sh
git clone https://github.com/kuberhealthy/kuberhealthy-helm.git
helm install kuberhealthy ./kuberhealthy-helm/charts/kuberhealthy \
  -n kuberhealthy \
  --create-namespace
```

## Upgrade From Source

```sh
git clone https://github.com/kuberhealthy/kuberhealthy-helm.git
helm upgrade kuberhealthy ./kuberhealthy-helm/charts/kuberhealthy \
  -n kuberhealthy
```

## Common Settings

- Set the namespace with `--namespace` or `--create-namespace`.
- Configure environment variables in `deployment.env`.
- Adjust replicas and rollout strategy in `deployment`.
- Set zone topology spread with `deployment.topologySpreadConstraints`. Hostname
  `podAntiAffinity` does not satisfy a zone constraint. Empty default leaves
  current scheduling unchanged.
- The chart enables `KH_LEADER_ELECTION_ENABLED=true` by default so
  `deployment.replicas > 1` stays single-leader for scheduling and reaping.
- The chart defaults `service.type` to `LoadBalancer`. Use `ClusterIP` for
  clusters without a cloud load balancer.

```sh
helm upgrade kuberhealthy ./kuberhealthy-helm/charts/kuberhealthy \
  -n kuberhealthy \
  --set service.type=ClusterIP
```

- Add annotations to the ServiceAccount with `serviceAccount.annotations`, for
  example an IAM role for IRSA or GKE Workload Identity.

To reach Kuberhealthy through an ingress controller, enable the Ingress:

```sh
helm upgrade kuberhealthy ./kuberhealthy-helm/charts/kuberhealthy \
  -n kuberhealthy \
  --set service.type=ClusterIP \
  --set ingress.enabled=true \
  --set ingress.className=nginx \
  --set 'ingress.hosts[0]=kuberhealthy.example.com'
```

With the Gateway API, attach an HTTPRoute to an existing Gateway instead:

```sh
helm upgrade kuberhealthy ./kuberhealthy-helm/charts/kuberhealthy \
  -n kuberhealthy \
  --set service.type=ClusterIP \
  --set httpRoute.enabled=true \
  --set 'httpRoute.parentRefs[0].name=public' \
  --set 'httpRoute.parentRefs[0].namespace=gateway-system' \
  --set 'httpRoute.hostnames[0]=kuberhealthy.example.com'
```

## Prometheus Scraping

By default, the chart adds Prometheus scrape annotations to the Service and pod
template.

Disable either set of annotations as needed:

```sh
helm upgrade kuberhealthy ./kuberhealthy-helm/charts/kuberhealthy \
  -n kuberhealthy \
  --set service.prometheusScrape.enabled=false \
  --set deployment.prometheusScrape.enabled=false
```

If you use Prometheus Operator, let the chart create a ServiceMonitor, and add
the labels your Prometheus `serviceMonitorSelector` matches:

```sh
helm upgrade kuberhealthy ./kuberhealthy-helm/charts/kuberhealthy \
  -n kuberhealthy \
  --set serviceMonitor.enabled=true \
  --set serviceMonitor.additionalLabels.release=kube-prometheus-stack
```

You can also apply the ServiceMonitor manifest from the main Kuberhealthy
repository:

```sh
kubectl apply -f https://raw.githubusercontent.com/kuberhealthy/kuberhealthy/main/deploy/serviceMonitor.yaml
```

## Alerts

With Prometheus Operator, the chart can also create a PrometheusRule with the
alerts from the main repository's `docs/prometheus/PROMETHEUS_RULES.yaml`:
HealthCheckFailed, HealthCheckStale and KuberhealthyNoLeader. Add the labels
your Prometheus `ruleSelector` matches:

```sh
helm upgrade kuberhealthy ./kuberhealthy-helm/charts/kuberhealthy \
  -n kuberhealthy \
  --set prometheusRule.enabled=true \
  --set prometheusRule.additionalLabels.release=kube-prometheus-stack
```

`prometheusRule.defaultRules` sets the `for` duration, the severity and how
long a check can go without a success before it counts as stale. Your own
rules go in `prometheusRule.additionalRules`.

## Release Process

Chart releases are tagged independently from the main Kuberhealthy application
repo. To release a new chart version:

1. Update `charts/kuberhealthy/Chart.yaml`.
2. Run `scripts/test.sh`.
3. Commit the chart change.
4. Tag the chart repository with the chart version, prefixed with `v`.
5. Push the tag.

For example:

```sh
git tag v1.0.0
git push origin v1.0.0
```

The pull request workflow validates chart changes with `scripts/test.sh`. The
release workflow validates the chart, packages it, and attaches the chart
archive to the GitHub release for the tag.

## Migration From The Main Repository

The chart previously lived in the main repository at
`deploy/helm/kuberhealthy`. New chart changes and releases should happen in this
repository. Users installing from a local checkout should update commands from:

```sh
helm install kuberhealthy deploy/helm/kuberhealthy -n kuberhealthy --create-namespace
```

to:

```sh
helm install kuberhealthy ./kuberhealthy-helm/charts/kuberhealthy -n kuberhealthy --create-namespace
```
