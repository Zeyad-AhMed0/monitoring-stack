# Role: dashboards

## Purpose
Downloads a curated list of community dashboards (Kubernetes cluster/pods
overview, Node Exporter Full) from grafana.com and applies each as a
`grafana_dashboard=1`-labeled ConfigMap, which the Grafana sidecar (enabled
in the `prometheus` role's rendered values.yaml) auto-imports — no manual
UI import, and dashboards survive Helm upgrades since they're independent
objects.

## Variables

| Variable | Default | Description |
|---|---|---|
| `grafana_dashboard_ids` | see `group_vars/all.yml` | List of `{id, name}` dashboards to import from grafana.com |
| `dashboards_import_enabled` | `true` | Set `false` to skip this role entirely (e.g. air-gapped environments with no internet egress to grafana.com) |

## Adding a Dashboard
Add an entry to `grafana_dashboard_ids` in `group_vars/all.yml`:
```yaml
grafana_dashboard_ids:
  - id: 12006
    name: "loki-dashboard-quickstart"
```
Re-run `ansible-playbook playbooks/monitoring.yml --tags dashboards`.

## Example

```yaml
- role: dashboards
```
