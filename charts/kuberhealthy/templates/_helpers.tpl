{{/* vim: set filetype=mustache: */}}
{{/*
Setup a chart name
*/}}
{{- define "kuberhealthy.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Return the appropriate apiVersion for RBAC APIs.
*/}}
{{- define "rbac.apiVersion" -}}
{{- if semverCompare "^1.8-0" .Capabilities.KubeVersion.GitVersion -}}
"rbac.authorization.k8s.io/v1"
{{- else -}}
"rbac.authorization.k8s.io/v1beta1"
{{- end -}}
{{- end -}}

{{/*
The port Kuberhealthy listens on, from deployment.env.KH_LISTEN_ADDRESS
(":8080" when unset), as a decimal number.
*/}}
{{- define "kuberhealthy.listenPort" -}}
{{- $env := .Values.deployment.env | default dict -}}
{{- $address := get $env "KH_LISTEN_ADDRESS" | default ":8080" | toString -}}
{{- /* atoi drops leading zeros, which YAML would read as an octal number */ -}}
{{- $port := last (splitList ":" $address) | atoi -}}
{{- if gt $port 0 }}{{ $port }}{{ else }}8080{{ end -}}
{{- end -}}
