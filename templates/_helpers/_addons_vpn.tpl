{{/*
Gluetun VPN sidecar container configuration
*/}}
{{- define "hwl.gluetun.sidecar" -}}
{{- $vpn := .Values.addons.vpn -}}
{{- if $vpn.enabled -}}
- name: gluetun
  {{- with $vpn.image }}
  image: {{ .repository | default "ghcr.io/qdm12/gluetun" }}:{{ .tag | default "v3.41.1" }}
  imagePullPolicy: {{ .pullPolicy | default "Always" }}
  {{- end }}
  securityContext:
    privileged: true {{/* Required for TUN device management */}}
    capabilities:
      add:
        - NET_ADMIN
        - NET_RAW
  env:
    {{- if dig "firewall" "outboundSubnets" nil $vpn }}
    - name: FIREWALL_OUTBOUND_SUBNETS
      value: {{ join "," $vpn.firewall.outboundSubnets | quote }}
    {{- end }}
    - name: TZ
      value: {{ default "UTC" (dig "config" "timezone" "UTC" $vpn) | quote }}
    - name: VPN_SERVICE_PROVIDER
      value: {{ required "VPN provider name is required" $vpn.provider.name | quote }}
    - name: VPN_TYPE
      value: {{ required "VPN connection type is required" $vpn.provider.type | quote }}
    - name: DNS_SERVER
      value: "off"
    - name: DNS_UPSTREAM_RESOLVER_TYPE
      value: "plain"
    - name: DNS_UPSTREAM_PLAIN_ADDRESSES
      value: "1.1.1.1,1.0.0.1"
    {{- if eq $vpn.provider.type "openvpn" }}
    {{- if dig "openvpn" "auth" "existingSecret" nil $vpn }}
    - name: OPENVPN_USER
      valueFrom:
        secretKeyRef:
          name: {{ $vpn.openvpn.auth.existingSecret }}
          key: {{ dig "openvpn" "auth" "existingSecretUsernameKey" "username" $vpn }}
    - name: OPENVPN_PASSWORD
      valueFrom:
        secretKeyRef:
          name: {{ $vpn.openvpn.auth.existingSecret }}
          key: {{ dig "openvpn" "auth" "existingSecretPasswordKey" "password" $vpn }}
    {{- else }}
    - name: OPENVPN_USER
      value: {{ required "OpenVPN username is required" (dig "openvpn" "auth" "username" "" $vpn) | quote }}
    - name: OPENVPN_PASSWORD
      value: {{ required "OpenVPN password is required" (dig "openvpn" "auth" "password" "" $vpn) | quote }}
    {{- end }}
    {{- end }}
    {{- if eq $vpn.provider.type "wireguard" }}
    {{- if dig "wireguard" "existingSecret" nil $vpn }}
    - name: WIREGUARD_PRIVATE_KEY
      valueFrom:
        secretKeyRef:
          name: {{ $vpn.wireguard.existingSecret }}
          key: privateKey
    {{- else }}
    - name: WIREGUARD_PRIVATE_KEY
      value: {{ required "WireGuard private key is required" (dig "wireguard" "privateKey" "" $vpn) | quote }}
    {{- end }}
    {{- if dig "wireguard" "addresses" nil $vpn }}
    - name: WIREGUARD_ADDRESSES
      value: {{ join "," $vpn.wireguard.addresses | quote }}
    {{- end }}
    {{- end }}
    {{- with dig "config" "serverSelection" dict $vpn }}
    {{- if .countries }}
    - name: SERVER_COUNTRIES
      value: {{ join "," .countries | quote }}
    {{- end }}
    {{- if .cities }}
    - name: SERVER_CITIES
      value: {{ join "," .cities | quote }}
    {{- end }}
    {{- if .hostnames }}
    - name: SERVER_HOSTNAMES
      value: {{ join "," .hostnames | quote }}
    {{- end }}
    {{- end }}
    {{- if or (dig "portForward" "enabled" false $vpn) (dig "config" "portForward" "enabled" false $vpn) }}
    - name: VPN_PORT_FORWARDING
      value: "on"
    {{- end }}
    {{- range $env := $vpn.additionalEnv }}
    {{- if hasKey $env "valueFrom" }}
    - {{- toYaml $env | nindent 6 }}
    {{- else }}
    - name: {{ $env.name }}
      {{- /* Trim matches v1.13.0, whose unquoted value lost a `|` block's trailing newline. */}}
      value: {{ if kindIs "string" $env.value }}{{ trim $env.value | quote }}{{ else }}{{ $env.value | quote }}{{ end }}
    {{- end }}
    {{- end }}

  {{- include "hwl.gluetun.volumeMounts" . | nindent 2 }}
{{- end }}
{{- end }}

{{/*
Gluetun volume mounts
*/}}
{{- define "hwl.gluetun.volumeMounts" -}}
{{- $vpn := .Values.addons.vpn -}}
{{- if $vpn.enabled }}
volumeMounts:
  - name: gluetun-config
    mountPath: /gluetun
{{- end }}
{{- end }}

{{/*
Gluetun volumes
*/}}
{{- define "hwl.gluetun.volumes" -}}
{{- $vpn := .Values.addons.vpn -}}
{{- if $vpn.enabled }}
- name: gluetun-config
  {{- if dig "persistence" "existingClaim" nil $vpn }}
  persistentVolumeClaim:
    claimName: {{ $vpn.persistence.existingClaim }}
  {{- else if dig "persistence" "enabled" false $vpn }}
  persistentVolumeClaim:
    claimName: {{ include "hwl.fullname" . }}-gluetun
  {{- else }}
  emptyDir: {}
  {{- end }}
{{- end }}
{{- end }}

{{/*
Gluetun PVC definition
*/}}
{{- define "hwl.gluetun.pvc" -}}
{{- $vpn := .Values.addons.vpn | default dict -}}
{{- if and $vpn.enabled (dig "persistence" "enabled" false $vpn) (not (dig "persistence" "existingClaim" nil $vpn)) }}
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: {{ include "hwl.fullname" . }}-gluetun
  labels:
    {{- include "hwl.labels" . | nindent 4 }}
spec:
  accessModes:
    - {{ dig "persistence" "accessMode" "ReadWriteOnce" $vpn | quote }}
  {{- with (dig "persistence" "storageClass" "" $vpn) }}
  {{- if eq "-" . }}
  storageClassName: ""
  {{- else }}
  storageClassName: {{ . }}
  {{- end }}
  {{- end }}
  resources:
    requests:
      storage: {{ dig "persistence" "size" "1Gi" $vpn | quote }}
{{- end }}
{{- end }}

{{/*
VPN NetworkPolicy. Gluetun shares the pod's network namespace, so its control
server (:8000) and any HTTP proxy/Shadowsocks it runs listen on the pod IP.
Allows ingress only on the pod's declared container ports, from anywhere.
*/}}
{{- define "hwl.gluetun.networkPolicy" -}}
{{- $ports := list -}}
{{- range .Values.ports }}
{{- $ports = append $ports (dict "port" .port "protocol" (.protocol | default "TCP")) -}}
{{- end }}
{{- /* Native sidecars in extraInitContainers keep serving after startup. */}}
{{- range concat (.Values.extraContainers | default list) (.Values.extraInitContainers | default list) }}
{{- range .ports }}
{{- $ports = append $ports (dict "port" .containerPort "protocol" (.protocol | default "TCP")) -}}
{{- end }}
{{- end }}
{{- if ((.Values.addons.cloudflareTunnel).pathFilter).enabled }}
{{- $ports = append $ports (dict "port" (.Values.addons.cloudflareTunnel.pathFilter.port | default 8880) "protocol" "TCP") -}}
{{- end -}}
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: {{ include "hwl.fullname" . }}-vpn
  labels:
    {{- include "hwl.labels" . | nindent 4 }}
spec:
  podSelector:
    {{- include "hwl.mainPodSelector" . | nindent 4 }}
  policyTypes:
    - Ingress
  {{- /* An empty ports list would allow every port, so no ports means deny-all. */}}
  {{- if $ports }}
  ingress:
    - ports:
        {{- range uniq $ports }}
        - protocol: {{ .protocol }}
          port: {{ .port }}
        {{- end }}
  {{- else }}
  ingress: []
  {{- end }}
{{- end }}
