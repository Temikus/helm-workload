# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed
- Default Gluetun image is v3.41.4 (was v3.41.3)

## [1.15.0] - 2026-12-21

### Added
- `extraInitContainers`: init containers passed through as written, run in order after `addons.init`. They run on every pod start and in every replica. Steps that run to completion finish before gluetun starts, so they bypass the VPN. Native sidecars (`restartPolicy: Always`) need Kubernetes 1.29+; later entries wait for their `startupProbe`, not their `readinessProbe`. Chart versions 1.14.0 and older silently ignore the key
- `addons.vpn.networkPolicy` also allows ports declared in `extraInitContainers`

## [1.14.0] - 2026-12-14

### Added
- `addons.postgres.persistence.mountPath`, for PostgreSQL 18+ images (set it to `/var/lib/postgresql` and `subPath: ""`)

### Fixed
- `imagePullSecrets` no longer runs into `serviceAccountName`, which made the pod spec invalid YAML
- `persistence.type: pvc` (or no type) and `persistence.existingClaim` now render a Deployment that mounts the PVC; before, no workload was rendered. With `useStatefulSet: true`, `existingClaim` is still ignored and the `storage` volumeClaimTemplate is kept. `persistence.extraVolumes` get PVCs on Deployments too
- StatefulSet `volumeClaimTemplates` render valid `accessModes`, `selector` and `storageClassName`
- `addons.vpn.portForward.enabled` now sets `VPN_PORT_FORWARDING`
- `addons.vpn.persistence.enabled` now creates the `<fullname>-gluetun` PVC the pod mounts
- `addons.vpn.additionalEnv` values render as strings, and entries may use `valueFrom`. String values are trimmed, as before, so a `|` block scalar's trailing newline is dropped
- Main Services and the `cf-path-filter` Service no longer send traffic to the Postgres addon pod. With the addon enabled, main pods get `app.kubernetes.io/component: app` and the Services select on it
- The Postgres default image stays on `15-alpine`; Renovate no longer proposes major Postgres bumps

### Changed
- Default Gluetun image is v3.41.3 (was v3.41.1)
- On upgrade with the Postgres addon enabled, or when enabling it later, main pods drop out of the chart's Services until their replacements are Ready. A StatefulSet with `updateStrategy: OnDelete` has no Service endpoints until its pods are deleted
- `useStatefulSet: true` with `persistence.type: pvc` no longer renders the unused `<fullname>` PVC, so `helm upgrade` deletes it. Back it up first if you mounted it yourself
- If you created `<fullname>-gluetun` by hand, set `addons.vpn.persistence.existingClaim` to it, or `helm upgrade` fails because the PVC belongs to no release
- `addons.postgres.persistence.subPath: ""` (or `null`) now mounts the volume root instead of falling back to `data`
- StatefulSet volumeClaimTemplates default `accessModes` to `ReadWriteOnce`. A StatefulSet created without `accessModes` couldn't create its PVCs; delete it with `kubectl delete sts --cascade=orphan` before upgrading
- A Deployment PVC fails to render without `persistence.size` (or `extraVolumes[].size`) instead of failing at apply time
- `persistence.extraVolumes` names `postgres` and `gluetun` fail on Deployments, because their PVCs would clash with the addon PVCs

## [1.13.0] - 2026-11-21

First release with the 1.12.0 changes below. 1.12.0 was never tagged.

## [1.12.0] - 2026-11-21

### Added
- `addons.postgres.runtimeClassName`: RuntimeClass for the Postgres pod; not inherited from the top-level `runtimeClassName`
- `addons.cloudflareTunnel.tunnel.runtimeClassName`: RuntimeClass for the operator's cloudflared pod, via the Tunnel CR's `deployPatch`
- `addons.postgres.networkPolicy`: opt-in NetworkPolicy allowing 5432 only from this release's main pods plus `from` peers
- `addons.vpn.networkPolicy`: opt-in NetworkPolicy allowing ingress only on declared container ports, so other pods can't reach gluetun's control server or proxies

### Fixed
- `networkPolicy` and `addons.cloudflareTunnel.networkPolicy` no longer select the Postgres addon pod, which they shared labels with and so cut off from its clients
- `networkPolicy.allowPortsIngress` with no `ports` declared rendered a rule allowing every port; it now denies all ingress

## [1.11.0] - 2026-11-11

### Added
- `runtimeClassName` and `automountServiceAccountToken` on the pod spec
- `networkPolicy.egress`: egress rules; non-empty adds `Egress` to `policyTypes`

## [1.10.1] - 2026-10-13

### Changed
- CI: pin tool versions, validate rendered manifests, and guard releases

## [1.10.0] - 2026-10-13

### Added
- `checksum/env` and `checksum/secret-env` pod template annotations, so changes to `env` or `secretEnv` roll the pods
- `checksum/cf-path-filter` pod template annotation, so changes to the Cloudflare Tunnel `pathFilter` nginx config roll the pods

### Fixed
- Blank whitespace-only line rendered before the checksum pod annotations

## [1.9.0] - 2026-09-15

Never tagged. First released in 1.10.0.

### Added
- `envFrom` passthrough for the main container (appended after chart-generated refs)
- `secretEnv`: same shape as `env`, rendered into a chart-owned Secret instead of a ConfigMap
- `annotations`: metadata annotations on the Deployment/StatefulSet object
- `addons.infisical`: renders an `InfisicalSecret` CR (secrets-operator), injects the managed Secret via `envFrom`, and sets `secrets.infisical.com/auto-reload` on the workload

## [1.8.0] - 2026-05-09

### Added
- `extraServices`: additional Service resources with several ports, custom types and mixed protocols

### Changed
- Default Gluetun image is pinned to a version instead of `latest`

## [1.7.1] - 2026-04-19

### Added
- `strategy`: rollout strategy for Deployments (`strategy`) and StatefulSets (`updateStrategy`)

## [1.7.0] - 2026-04-07

### Added
- `networkPolicy`: general-purpose NetworkPolicy with port-derived, explicit, or deny-all ingress

## [1.6.0] - 2026-04-04

### Fixed
- `addons.cloudflareTunnel.networkPolicy` now allows the `pathFilter` port when both are enabled

## [1.5.1] - 2025

### Fixed
- CI: add `--verify=false` for helm-unittest plugin install

## [1.5.0] - 2025

### Changed
- Prepared chart for open-source release
- Updated schema defaults to match values.yaml

### Added
- Configurable pod and container security contexts

### Fixed
- Labels no longer applied to StatefulSet `spec.selector` incorrectly

## [1.4.0] - 2025

### Changed
- PostgreSQL addon refactored from sidecar to separate Deployment + Service

## [1.3.3] - 2025

### Fixed
- Security context handling fixes
- Schema defaults aligned with values.yaml

### Added
- Ability to change pod security context
- Force mode for helm push script

## [1.3.1] - 2025

### Security
- Hardened pathFilter nginx sidecar (non-root, read-only root filesystem, no privilege escalation)

## [1.3.0] - 2025

### Fixed
- Fixed tunnelRef.kind mismatch when using existing tunnels vs created tunnels

### Changed
- Replaced broken Cloudflare Tunnel path support with pathFilter nginx sidecar proxy

## [1.2.0] - 2025

### Added
- Cloudflare Tunnel addon with secret management, TunnelBinding, and optional NetworkPolicy

## [1.1.0] - 2025

### Added
- Support for extra containers (`extraContainers`) and extra volumes (`extraVolumes`)

## [1.0.0] - 2024

### Changed
- Inlined all helpers, dropped external `hwl` library chart dependency
- Chart is now fully self-contained

### Added
- Comprehensive unit tests for all templates
- JSON Schema validation (`values.schema.json`)
- Init container addon
- VPN addon (Gluetun-based, OpenVPN/WireGuard)
- PostgreSQL sidecar addon

## [0.x] - 2024

### Added
- Initial release with Deployment/StatefulSet support
- Service, Ingress, HPA, PVC, ServiceAccount templates
- Persistence with multiple volume support
- Host networking option
