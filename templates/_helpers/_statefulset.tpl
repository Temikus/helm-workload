{{/*
StatefulSet template
*/}}
{{- define "hwl.statefulset" -}}
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: {{ include "hwl.fullname" . }}
  labels:
    {{- include "hwl.labels" . | nindent 4 }}
  {{- with (include "hwl.workloadAnnotations" .) }}
  annotations:
    {{- . | nindent 4 }}
  {{- end }}
spec:
  replicas: {{ .Values.replicaCount }}
  {{- with .Values.strategy }}
  updateStrategy:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  selector:
    matchLabels:
      {{- include "hwl.selectorLabels" . | nindent 6 }}
  serviceName: {{ include "hwl.fullname" . }}-headless
  template:
    metadata:
      labels:
        {{- include "hwl.selectorLabels" . | nindent 8 }}
        {{- with .Values.podLabels }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
      annotations:
        kubectl.kubernetes.io/default-container: {{ .Chart.Name }}
        {{- with (include "hwl.podChecksumAnnotations" .) }}
        {{- . | trim | nindent 8 }}
        {{- end }}
        {{- with .Values.podAnnotations }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
    spec:
      {{- include "hwl.pod" . | nindent 6 }}
  {{- /* Ignores existingClaim: releases already have this VCT, and VCTs are immutable. */}}
  {{- $hasVctStorage := .Values.persistence.enabled }}
  {{- $hasVctExtra := and .Values.persistence.enabled .Values.persistence.extraVolumes }}
  {{- if or $hasVctStorage $hasVctExtra }}
  volumeClaimTemplates:
    {{- if $hasVctStorage }}
    - apiVersion: v1
      kind: PersistentVolumeClaim
      metadata:
        name: storage
        {{- with .Values.persistence.extraPvcLabels }}
        labels:
          {{- toYaml . | nindent 10 }}
        {{- end }}
      spec:
        accessModes:
          {{- range (.Values.persistence.accessModes | default (list "ReadWriteOnce")) }}
          - {{ . | quote }}
          {{- end }}
        {{- with .Values.persistence.storageClassName }}
        storageClassName: {{ . }}
        {{- end }}
        resources:
          requests:
            storage: {{ .Values.persistence.size }}
        {{- with .Values.persistence.selectorLabels }}
        selector:
          matchLabels:
            {{- toYaml . | nindent 12 }}
        {{- end }}
    {{- end }}
    {{- if $hasVctExtra }}
    {{- range .Values.persistence.extraVolumes }}
    - metadata:
        name: {{ .name }}
        {{- with .labels }}
        labels:
          {{- toYaml . | nindent 10 }}
        {{- end }}
        {{- with .annotations }}
        annotations:
          {{- toYaml . | nindent 10 }}
        {{- end }}
      spec:
        accessModes:
          {{- range (.accessModes | default (list "ReadWriteOnce")) }}
          - {{ . | quote }}
          {{- end }}
        {{- if .storageClassName }}
        storageClassName: {{ .storageClassName }}
        {{- end }}
        resources:
          requests:
            storage: {{ .size | quote }}
        {{- with .selectorLabels }}
        selector:
          matchLabels:
            {{- toYaml . | nindent 12 }}
        {{- end }}
    {{- end }}
    {{- end }}
  {{- end }}
{{- end }}
