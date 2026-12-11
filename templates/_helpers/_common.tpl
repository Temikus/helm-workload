{{/*
Common naming helpers
*/}}
{{- define "hwl.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "hwl.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "hwl.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "hwl.labels" -}}
helm.sh/chart: {{ include "hwl.chart" . }}
{{ include "hwl.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "hwl.selectorLabels" -}}
app.kubernetes.io/name: {{ include "hwl.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Main workload pod labels, also the selector of the chart's Services. The postgres
pod shares selectorLabels, so with that addon on this adds component: app to keep
it out of the Services. Keep it out of workload spec.selector, which is immutable.
*/}}
{{- define "hwl.mainPodLabels" -}}
{{ include "hwl.selectorLabels" . }}
{{- if ((.Values.addons).postgres).enabled }}
app.kubernetes.io/component: app
{{- end }}
{{- end }}

{{/*
LabelSelector for this release's main workload pods. The postgres addon pod
carries the same selector labels and differs only by its component label.
*/}}
{{- define "hwl.mainPodSelector" -}}
matchLabels:
  {{- include "hwl.selectorLabels" . | nindent 2 }}
matchExpressions:
  - key: app.kubernetes.io/component
    operator: NotIn
    values:
      - postgres
{{- end }}

{{/*
Service Account Name
*/}}
{{- define "hwl.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "hwl.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Environment ConfigMap Name
*/}}
{{- define "hwl.env-configMapName" -}}
{{- default (include "hwl.fullname" .) }}
{{- end }}

{{/*
Default Service Name for Ingress
*/}}
{{- define "hwl.defaultServiceName" -}}
{{- if and .Values.ports (kindIs "slice" .Values.ports) }}
  {{- $prefix := (index .Values.ports 0).service.name | default (index .Values.ports 0).name }}
  {{- $prefix}}-{{ include "hwl.fullname" . }}
{{- else }}
  {{- include "hwl.fullname" . }}
{{- end }}
{{- end }}

{{/*
Default Service Port for Ingress
*/}}
{{- define "hwl.defaultServicePort" -}}
{{- if and .Values.ports (kindIs "slice" .Values.ports) }}
  {{- (index .Values.ports 0).service.port | default (index .Values.ports 0).port }}
{{- else }}
  {{- fail "Unable to determine default port" }}
{{- end }}
{{- end }}

{{/*
Deployment/StatefulSet metadata annotations: user-supplied ones win over addon-generated
*/}}
{{/*
Pod template checksums so env changes roll the pods.
Hashes values, not the rendered object: its labels carry the chart version, which would restart pods on every chart bump.
*/}}
{{- define "hwl.podChecksumAnnotations" -}}
{{- with .Values.env }}
checksum/env: {{ toYaml . | sha256sum }}
{{- end }}
{{- with .Values.secretEnv }}
checksum/secret-env: {{ toYaml . | sha256sum }}
{{- end }}
{{- if ((.Values.addons.cloudflareTunnel).pathFilter).enabled }}
checksum/cf-path-filter: {{ include "hwl.cloudflareTunnel.pathFilter.nginxConf" . | sha256sum }}
{{- end }}
{{- end }}

{{- define "hwl.workloadAnnotations" -}}
{{- $ann := (include "hwl.infisical.annotations" . | fromYaml) -}}
{{- $ann = mergeOverwrite $ann (.Values.annotations | default dict) -}}
{{- with $ann }}
{{- toYaml . }}
{{- end }}
{{- end }}

{{/*
True when the workload renders as a StatefulSet rather than a Deployment.
*/}}
{{- define "hwl.isStatefulSet" -}}
{{- $sts := list "sts" "StatefulSet" "statefulset" -}}
{{- if or .Values.useStatefulSet (and .Values.persistence.enabled (not .Values.persistence.existingClaim) (has .Values.persistence.type $sts)) -}}
true
{{- end -}}
{{- end }}
