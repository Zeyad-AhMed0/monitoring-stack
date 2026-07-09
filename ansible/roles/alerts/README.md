# Role: alerts

## Purpose
Renders `PrometheusRule` alert definitions (node CPU/memory/disk, pod
crash-loops/OOMKills, monitoring-stack self-health) from templated
thresholds and applies them directly to the cluster — auto-discovered by
Prometheus because `ruleSelectorNilUsesHelmValues: false` is set in the
`prometheus` role.

## Variables

| Variable | Default | Description |
|---|---|---|
| `alerts_high_cpu_threshold` | `85` | Percent CPU usage that triggers `HighNodeCPU` |
| `alerts_high_memory_threshold` | `90` | Percent memory usage that triggers `HighNodeMemory` |
| `alerts_disk_full_threshold` | `10` | Percent free space below which `NodeDiskFull` fires |
| `alerts_crashloop_restart_count` | `3` | Restart count in 15 minutes that triggers `PodCrashLoopBackOff` |
| `alerts_app_job_label_regex` | `.*app.*` | Regex matching your application's ServiceMonitor job label for `ApplicationDown` — **adjust to your actual app's job name** |

## Adjusting Thresholds Per Environment
Override in `inventories/production/group_vars/all.yml` for stricter
production thresholds vs. more lenient dev thresholds:
```yaml
alerts_high_cpu_threshold: 75   # stricter in production
```

## Example

```yaml
- role: alerts
  vars:
    alerts_crashloop_restart_count: 5
```
