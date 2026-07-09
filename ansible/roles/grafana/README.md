# Role: grafana

## Purpose
Grafana is deployed as part of the `kube-prometheus-stack` Helm release (see
the `prometheus` role). This role handles everything that only makes sense
**after** that install: waiting for the pod to be Ready, and confirming the
Prometheus + Loki datasources are actually healthy via Grafana's own API —
not just "pod is Running" but "Grafana can talk to what it's supposed to."

## Why this is a separate role from `prometheus`
Keeps "did Helm apply the chart" concerns (prometheus role) separate from
"is the resulting application actually working" concerns (this role) —
matches the requested modular role layout and makes it trivial to re-run
just the health check (`--tags grafana`) without touching Helm state.

## Variables

| Variable | Default | Description |
|---|---|---|
| `grafana_wait_for_ready` | `true` | Block until the Grafana pod reports `Running` |
| `grafana_ready_timeout` | `180` | Seconds to wait before giving up |
| `grafana_datasource_check_enabled` | `true` | Runs a temporary port-forward + API health check for both datasources |

## Example

```yaml
- role: grafana
  vars:
    grafana_ready_timeout: 300
```
