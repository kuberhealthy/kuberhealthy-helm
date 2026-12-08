#!/usr/bin/env bash
set -euo pipefail

chart="charts/kuberhealthy"
release_dir=".cr-release-packages"
tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

helm lint "$chart"
helm template kuberhealthy "$chart" --namespace kuberhealthy --include-crds > "$tmp_dir/default.yaml"
mkdir -p "$release_dir"
helm package "$chart" --destination "$release_dir"

if grep -q 'docker.io/kuberhealthy/kuberhealthy:main' "$tmp_dir/default.yaml"; then
  echo "default render must not use the mutable main image tag"
  exit 1
fi

helm template kuberhealthy "$chart" \
  --namespace kuberhealthy \
  --set securityContext.enabled=false > "$tmp_dir/no-security-context.yaml"
if grep -q 'allowPrivilegeEscalation:' "$tmp_dir/no-security-context.yaml"; then
  echo "securityContext.enabled=false should omit container securityContext fields"
  exit 1
fi

helm template kuberhealthy "$chart" \
  --namespace kuberhealthy \
  --set podDisruptionBudget.minAvailable=0 > "$tmp_dir/pdb-zero.yaml"
if ! grep -q 'minAvailable: 0' "$tmp_dir/pdb-zero.yaml"; then
  echo "podDisruptionBudget.minAvailable=0 should render minAvailable: 0"
  exit 1
fi

helm template kuberhealthy "$chart" \
  --namespace kuberhealthy \
  --set 'serviceAccount.annotations.eks\.amazonaws\.com/role-arn=arn:aws:iam::123456789012:role/kuberhealthy' \
  > "$tmp_dir/sa-annotations.yaml"
if ! grep -q 'eks.amazonaws.com/role-arn: arn:aws:iam::123456789012:role/kuberhealthy' "$tmp_dir/sa-annotations.yaml"; then
  echo "serviceAccount.annotations should render on the ServiceAccount"
  exit 1
fi

if grep -q 'kind: Ingress' "$tmp_dir/default.yaml"; then
  echo "default render must omit the Ingress"
  exit 1
fi

helm template kuberhealthy "$chart" \
  --namespace kuberhealthy \
  --set ingress.enabled=true \
  > "$tmp_dir/ingress-any-host.yaml"
if grep -q 'host:' "$tmp_dir/ingress-any-host.yaml"; then
  echo "ingress.enabled=true without hosts should render a rule for any host"
  exit 1
fi

helm template kuberhealthy "$chart" \
  --namespace kuberhealthy \
  --set ingress.enabled=true \
  --set ingress.className=nginx \
  --set 'ingress.hosts[0]=kuberhealthy.example.com' \
  --set 'ingress.tls[0].secretName=kuberhealthy-tls' \
  > "$tmp_dir/ingress.yaml"
for want in 'kind: Ingress' 'ingressClassName: nginx' 'host: "kuberhealthy.example.com"' 'secretName: kuberhealthy-tls' 'number: 80'; do
  if ! grep -q "$want" "$tmp_dir/ingress.yaml"; then
    echo "ingress.enabled=true should render an Ingress with $want"
    exit 1
  fi
done

# CRD OpenAPI also names this field; check the live objects only.
helm template kuberhealthy "$chart" --namespace kuberhealthy > "$tmp_dir/no-crds.yaml"
if grep -q 'topologySpreadConstraints:' "$tmp_dir/no-crds.yaml"; then
  echo "default render must omit topologySpreadConstraints"
  exit 1
fi

helm template kuberhealthy "$chart" \
  --namespace kuberhealthy \
  --set-json 'deployment.topologySpreadConstraints=[{"maxSkew":1,"topologyKey":"topology.kubernetes.io/zone","whenUnsatisfiable":"ScheduleAnyway","labelSelector":{"matchLabels":{"app":"kuberhealthy"}}}]' \
  > "$tmp_dir/tsc.yaml"
if ! grep -q 'topologyKey: topology.kubernetes.io/zone' "$tmp_dir/tsc.yaml"; then
  echo "deployment.topologySpreadConstraints should render on the pod spec"
  exit 1
fi

if grep -q 'kind: ServiceMonitor' "$tmp_dir/no-crds.yaml"; then
  echo "default render must omit the ServiceMonitor"
  exit 1
fi
if grep -q 'kind: PrometheusRule' "$tmp_dir/no-crds.yaml"; then
  echo "default render must not create a PrometheusRule"
  exit 1
fi

helm template kuberhealthy "$chart" \
  --namespace kuberhealthy \
  --set serviceMonitor.enabled=true \
  --set serviceMonitor.additionalLabels.release=kube-prometheus-stack \
  > "$tmp_dir/servicemonitor.yaml"
for want in 'kind: ServiceMonitor' 'release: kube-prometheus-stack' 'port: http' 'path: /metrics' 'interval: 30s'; do
  if ! grep -q "$want" "$tmp_dir/servicemonitor.yaml"; then
    echo "serviceMonitor.enabled=true should render a ServiceMonitor with $want"
    exit 1
  fi
done

helm template kuberhealthy "$chart" \
  --namespace kuberhealthy \
  --set prometheusRule.enabled=true > "$tmp_dir/prometheusrule.yaml"
if ! grep -q 'description: "HealthCheck {{ $labels.check }} in {{ $labels.namespace }} is failing."' "$tmp_dir/prometheusrule.yaml"; then
  echo "prometheusRule.enabled=true should render the default alerts with Prometheus templating intact"
  exit 1
fi

helm template kuberhealthy "$chart" \
  --namespace kuberhealthy \
  --set prometheusRule.enabled=true \
  --set prometheusRule.defaultRules.enabled=false > "$tmp_dir/prometheusrule-empty.yaml"
if grep -q 'kind: PrometheusRule' "$tmp_dir/prometheusrule-empty.yaml"; then
  echo "a PrometheusRule without any rules must not be rendered"
  exit 1
fi

helm template kuberhealthy "$chart"   --namespace kuberhealthy   --set 'imagePullSecrets[0].name=registry-a'   --set 'imagePullSecrets[1].name=registry-b' > "$tmp_dir/pull-secrets.yaml"
if ! grep -q -- '- name: registry-b' "$tmp_dir/pull-secrets.yaml"; then
  echo "imagePullSecrets should render every pull secret"
  exit 1
fi

helm template kuberhealthy "$chart"   --namespace kuberhealthy   --set 'deployment.command={/app/kuberhealthy,--example-flag}' > "$tmp_dir/command.yaml"
if ! grep -q -- '- --example-flag' "$tmp_dir/command.yaml"; then
  echo "deployment.command should render each item as its own list entry"
  exit 1
fi

if ! grep -q 'containerPort: 8080' "$tmp_dir/default.yaml" || ! grep -q 'prometheus.io/port: "8080"' "$tmp_dir/default.yaml"; then
  echo "default render should listen and be scraped on port 8080"
  exit 1
fi

helm template kuberhealthy "$chart"   --namespace kuberhealthy   --set deployment.env.KH_LISTEN_ADDRESS=0.0.0.0:9090 > "$tmp_dir/listen-port.yaml"
for want in 'containerPort: 9090' 'prometheus.io/port: "9090"'; do
  if ! grep -q "$want" "$tmp_dir/listen-port.yaml"; then
    echo "deployment.env.KH_LISTEN_ADDRESS should set the container port, found no $want"
    exit 1
  fi
done
if grep -q 'port: 8080' "$tmp_dir/listen-port.yaml"; then
  echo "the probes should follow deployment.env.KH_LISTEN_ADDRESS"
  exit 1
fi
if [ "$(grep -c '            port: http$' "$tmp_dir/listen-port.yaml")" -ne 2 ] || ! grep -q 'targetPort: http' "$tmp_dir/listen-port.yaml"; then
  echo "both probes and the Service should target the named http port"
  exit 1
fi

helm template kuberhealthy "$chart"   --namespace kuberhealthy   --set deployment.env.KH_LISTEN_ADDRESS=:9090   --set deployment.prometheusScrape.port=9191 > "$tmp_dir/scrape-port.yaml"
if ! grep -q 'prometheus.io/port: "9191"' "$tmp_dir/scrape-port.yaml"; then
  echo "an explicit deployment.prometheusScrape.port should win over KH_LISTEN_ADDRESS"
  exit 1
fi

helm template kuberhealthy "$chart"   --namespace kuberhealthy   --set-string deployment.env.KH_LISTEN_ADDRESS=:010000 > "$tmp_dir/listen-port-zero.yaml"
for want in 'containerPort: 10000' 'prometheus.io/port: "10000"'; do
  if ! grep -q "$want" "$tmp_dir/listen-port-zero.yaml"; then
    echo "a listen port with a leading zero should render as decimal, found no $want"
    exit 1
  fi
done
