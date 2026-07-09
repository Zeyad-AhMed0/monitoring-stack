# Role: namespace

## Purpose
Creates the Kubernetes namespace all monitoring components live in (default:
`monitoring`, or `monitoring-dev` per `inventories/dev/group_vars/all.yml`),
with consistent labels for auditability.

## Variables

| Variable | Default | Description |
|---|---|---|
| `monitoring_namespace` | `monitoring` | Namespace name — set per environment in inventory group_vars |
| `namespace_labels` | `{purpose: monitoring, managed-by: ansible}` | Labels applied to the namespace object |

## Example

```yaml
- role: namespace
  vars:
    namespace_labels:
      purpose: monitoring
      managed-by: ansible
      team: platform
```
