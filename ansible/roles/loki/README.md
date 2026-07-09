# Role: loki

## Purpose
Renders a production `values.yaml` from centralized variables and installs/
upgrades the `loki` Helm chart in SingleBinary deployment mode (appropriate
log volume for a graduation-project cluster; see the chart's docs for the
distributed/microservices mode if scaling further).

## Key Variables

| Variable | Default | Description |
|---|---|---|
| `loki_chart_version` | `6.16.0` | Pinned chart version |
| `loki_retention_period` | `336h` (14 days) | How long logs are kept before the compactor deletes them |
| `loki_storage_size` | `20Gi` | PVC size for chunks/index |
| `storage_class_name` | inherited from group_vars | Same StorageClass used across the stack |
| `loki_ingestion_rate_mb` / `loki_ingestion_burst_size_mb` | `8` / `16` | Per-tenant ingestion caps, protects Loki from one noisy app |

## Important: Release Name Consistency
The `prometheus` role's Grafana datasource URL and the `alloy` role's push
endpoint both derive from `loki_release_name` (default `loki`) — if you
change this variable, it propagates correctly to both, since none of them
hardcode the string `loki-gateway` directly.

## Example

```yaml
- role: loki
  vars:
    loki_retention_period: "720h"   # 30 days
```
