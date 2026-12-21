{{/*
Pod template spec
*/}}
{{- define "hwl.pod" -}}
{{- with .Values.imagePullSecrets -}}
imagePullSecrets:
  {{- toYaml . | nindent 2 }}
{{ end -}}
serviceAccountName: {{ include "hwl.serviceAccountName" . }}
{{- if not (kindIs "invalid" .Values.automountServiceAccountToken) }}
automountServiceAccountToken: {{ .Values.automountServiceAccountToken }}
{{- end }}
{{- with .Values.runtimeClassName }}
runtimeClassName: {{ . }}
{{- end }}
{{- if (.Values.shareProcessNamespace) }}
shareProcessNamespace: true
{{- end }}
securityContext:
    {{- toYaml .Values.podSecurityContext | nindent 2}}
{{ if .Values.hostNetwork.enabled }}
hostNetwork: true
{{- end }}
{{- if or .Values.addons.init.enabled .Values.extraInitContainers }}
initContainers:
  {{- if .Values.addons.init.enabled }}
  {{- include "hwl.init.container" . | nindent 2 }}
  {{- end }}
  {{- range .Values.extraInitContainers }}
  - {{- toYaml . | nindent 4 }}
  {{- end }}
{{- end }}
containers:
  {{- /* If enabled, VPN sidecar needs to start first */}}
  {{- if .Values.addons.vpn.enabled }}
  {{- include "hwl.gluetun.sidecar" . | nindent 2 }}
  {{- end }}

  {{- /* If enabled, Cloudflare Tunnel path-filter sidecar */}}
  {{- if ((.Values.addons.cloudflareTunnel).pathFilter).enabled }}
  {{- include "hwl.cloudflareTunnel.pathFilter.sidecar" . | nindent 2 }}
  {{- end }}
  {{- /* Extra sidecar containers */}}
  {{- range .Values.extraContainers }}
  - {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- /* Main application container */}}
  - name: {{ .Chart.Name }}
    {{- include "hwl.container" . | nindent 4 }}
{{- with .Values.nodeSelector }}
nodeSelector:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- with .Values.affinity }}
affinity:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- with .Values.tolerations }}
tolerations:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- $isSts := include "hwl.isStatefulSet" . }}
{{- $needsStoragePvc := and .Values.persistence.enabled (not $isSts) }}
{{- $needsExtraPvcs := and .Values.persistence.enabled (not $isSts) .Values.persistence.extraVolumes }}
{{- if or $needsStoragePvc $needsExtraPvcs ((.Values.addons.vpn).enabled) ((.Values.addons.cloudflareTunnel).pathFilter).enabled ((.Values.volumes).host) (.Values.extraVolumes) }}
volumes:
{{- if $needsStoragePvc }}
  - name: storage
    persistentVolumeClaim:
      claimName: {{ include "hwl.pvcName" . }}
{{- end }}
{{- if $needsExtraPvcs }}
  {{- range .Values.persistence.extraVolumes }}
  - name: {{ .name }}
    persistentVolumeClaim:
      claimName: {{ include "hwl.fullname" $ }}-{{ .name }}
  {{- end }}
{{- end }}
{{- with .Values.volumes }}
  {{- range .host }}
  - name: {{ .name }}
    {{- /* DEPRECATED: support for string based hostPath */}}
    {{- if kindIs "string" .hostPath }}
    hostPath:
      path: {{ .hostPath }}
    {{- else if kindIs "map" .hostPath }}
    hostPath:
      path: {{ .hostPath.path }}
      type: {{ .hostPath.type }}
    {{- end }}
  {{- end }}
{{- end }}
{{- if ((.Values.addons.vpn).enabled) }}
  {{- include "hwl.gluetun.volumes" . | nindent 2 }}
{{- end }}

{{- if ((.Values.addons.cloudflareTunnel).pathFilter).enabled }}
  {{- include "hwl.cloudflareTunnel.pathFilter.volumes" . | nindent 2 }}
{{- end }}
{{- range .Values.extraVolumes }}
  - {{- toYaml . | nindent 4 }}
{{- end }}
{{- end }}
{{- end }}
