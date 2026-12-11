{{/*
PVC template
*/}}
{{- define "hwl.pvc" -}}
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: {{ include "hwl.fullname" . }}
  labels:
    {{- include "hwl.labels" . | nindent 4 }}
    {{- with .Values.persistence.extraPvcLabels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- with .Values.persistence.annotations  }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with .Values.persistence.finalizers  }}
  finalizers:
    {{- toYaml . | nindent 4 }}
  {{- end }}
spec:
  accessModes:
    {{- range (.Values.persistence.accessModes | default (list "ReadWriteOnce")) }}
    - {{ . | quote }}
    {{- end }}
  resources:
    requests:
      storage: {{ required "persistence.size is required" .Values.persistence.size | quote }}
  {{- with .Values.persistence.storageClassName }}
  storageClassName: {{ . }}
  {{- end }}
  {{- with .Values.persistence.selectorLabels }}
  selector:
    matchLabels:
    {{- toYaml . | nindent 6 }}
  {{- end }}
{{- end }}

{{/*
Extra PVCs for Deployment persistence.extraVolumes
*/}}
{{- define "hwl.pvc.extra" -}}
{{- range $idx, $vol := .Values.persistence.extraVolumes }}
{{- if has $vol.name (list "postgres" "gluetun") }}
{{- fail (printf "persistence.extraVolumes name %q is reserved: its PVC would clash with the %s addon's PVC" $vol.name $vol.name) }}
{{- end }}
{{- if gt $idx 0 }}
---
{{- end }}
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: {{ include "hwl.fullname" $ }}-{{ $vol.name }}
  labels:
    {{- include "hwl.labels" $ | nindent 4 }}
    {{- with $vol.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- with $vol.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
spec:
  accessModes:
    {{- range ($vol.accessModes | default (list "ReadWriteOnce")) }}
    - {{ . | quote }}
    {{- end }}
  resources:
    requests:
      storage: {{ required (printf "persistence.extraVolumes %q: size is required" $vol.name) $vol.size | quote }}
  {{- with $vol.storageClassName }}
  storageClassName: {{ . }}
  {{- end }}
  {{- with $vol.selectorLabels }}
  selector:
    matchLabels:
      {{- toYaml . | nindent 6 }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
Return the PVC name to use
*/}}
{{- define "hwl.pvcName" -}}
{{- if .Values.persistence.existingClaim }}
{{- .Values.persistence.existingClaim }}
{{- else }}
{{- include "hwl.fullname" . }}
{{- end }}
{{- end }}