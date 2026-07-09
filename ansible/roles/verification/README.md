# Role: verification

## Purpose
Fully read-only health check of the entire monitoring stack: namespace
existence, pod phases, PVC binding status, Services, Ingress, Helm release
status for every release, and recent Kubernetes events. Used both as the
final step of `playbooks/monitoring.yml`/`playbooks/upgrade.yml` and
standalone via `playbooks/verify.yml`.

## Behavior Control

| Variable | Default | Description |
|---|---|---|
| `verification_checks_enabled.*` | all `true` | Toggle individual checks on/off |
| `verification_fail_on_error` | `true` | If `true`, unhealthy pods or unbound PVCs fail the play (good for CI gating); if `false`, only reports warnings |
| `verification_expected_helm_releases` | kps, loki, alloy | Releases to check `helm status` for |

## Example — CI-friendly, non-blocking mode

```yaml
- role: verification
  vars:
    verification_fail_on_error: false
```

## Example — standalone daily health check

```bash
ansible-playbook -i inventories/production/hosts.ini playbooks/verify.yml
```
