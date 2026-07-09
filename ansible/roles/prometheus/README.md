# Role: prometheus

## Purpose
Renders a production `values.yaml` from centralized variables and installs/
upgrades the `kube-prometheus-stack` Helm chart, which bundles:
Prometheus, Alertmanager, Grafana (base install), node-exporter, and
kube-state-metrics.

## How it stays idempotent
`kubernetes.core.helm` compares the desired chart+values against the live
Helm release and only applies a change if something actually drifted —
re-running this role with no variable changes results in `changed: false`.
`atomic: true` ensures any failed upgrade auto-rolls-back instead of leaving
a half-applied release.

## Templates
- `templates/values.yaml.j2` — renders every configurable field from
  `group_vars`/inventory vars. Never hand-edit the rendered file at
  `/tmp/kps-values-<env>.yaml`; edit variables instead and re-run.

## Key Variables

| Variable | Default | Description |
|---|---|---|
| `kube_prometheus_stack_chart_version` | `62.7.0` | Pinned chart version — bump deliberately via `playbooks/upgrade.yml` |
| `storage_class_name` | `ebs-sc` (prod) / `local-path` (dev) | StorageClass for Prometheus/Alertmanager/Grafana PVCs |
| `prometheus_retention` / `prometheus_retention_size` | `15d` / `10GB` | Metric retention limits |
| `grafana_admin_password` | `CHANGE_ME_VAULT_THIS` | **Must be overridden via Ansible Vault, never committed in plaintext** |
| `grafana_ingress_enabled` | `false` | Set `true` once your Ingress controller decision is finalized |

See `docs/05-variables.md` for the full variable reference.

## Example

```yaml
- role: prometheus
  vars:
    kube_prometheus_stack_chart_version: "63.0.0"
```
