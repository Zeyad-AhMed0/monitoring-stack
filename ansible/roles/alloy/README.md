# Role: alloy

## Purpose
Renders a values.yaml wiring Grafana Alloy's log-shipping pipeline
(`discovery.kubernetes` → `discovery.relabel` → `loki.source.kubernetes` →
`loki.write`) and installs/upgrades the Helm release as a DaemonSet so every
node's local container logs get tailed and pushed to Loki.

## Depends On
Must run after the `loki` role — the push endpoint URL is built from
`loki_release_name`, and while Helm install itself doesn't hard-fail if Loki
isn't up yet, Alloy will just queue/retry pushes until Loki is reachable.

## Variables

| Variable | Default | Description |
|---|---|---|
| `alloy_chart_version` | `0.12.0` | Pinned chart version |
| `alloy_toleration_control_plane` | `true` | Ensures control-plane node logs are also collected (kubeadm control-plane nodes are tainted by default) |
| `alloy_rbac_create` | `true` | Alloy needs cluster-wide read access to Pods/Nodes for log-to-metadata correlation — this is a known, accepted broad permission (see the original monitoring repo's `docs/10-security.md`) |

## Post-install Check
This role automatically compares the number of running Alloy pods to the
number of cluster nodes and prints a warning if they don't match — the most
common real-world Alloy misconfiguration (missing control-plane toleration).

## Example

```yaml
- role: alloy
```
