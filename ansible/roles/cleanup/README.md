# Role: cleanup

## Purpose
Uninstalls every Helm release in the stack, in reverse dependency order
(Alloy → Loki → kube-prometheus-stack), used by `playbooks/uninstall.yml`.

## Safety Model
By default this role is **non-destructive to data**:
- `cleanup_delete_pvcs: false` — PVCs (and therefore Prometheus/Loki/Grafana
  data) are left behind after `helm uninstall`, since Helm doesn't delete
  PVCs it didn't directly own as chart-templated resources in most charts'
  default behavior anyway, and this role does not force it.
- `cleanup_delete_namespace: false` — the namespace itself survives.

To fully wipe everything (dev/test teardown):
```bash
ansible-playbook playbooks/uninstall.yml \
  -e cleanup_delete_namespace=true \
  -e cleanup_delete_pvcs=true
```

## Variables

| Variable | Default | Description |
|---|---|---|
| `cleanup_helm_releases` | `[alloy, loki, kps]` in that order | Releases to uninstall, reverse dependency order |
| `cleanup_delete_pvcs` | `false` | Set `true` via `-e` to actually delete data |
| `cleanup_delete_namespace` | `false` | Set `true` via `-e` to actually delete the namespace |

## Example

```yaml
- role: cleanup
```
Always invoked through `playbooks/uninstall.yml`, which requires an
interactive `yes` confirmation before this role runs at all.
