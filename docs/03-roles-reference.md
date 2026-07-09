# Roles Reference

Each role under `ansible/roles/` follows the standard Ansible role layout —
`tasks/`, `defaults/`, `vars/`, `templates/` (where relevant), `handlers/`,
`meta/`, and its own `README.md` with full variable documentation. This
document is a one-page index; read each role's own `README.md` for details.

| Role | Runs `helm`? | Runs `kubectl`/k8s API directly? | Idempotent via |
|---|---|---|---|
| `prerequisites` | no | `kubectl cluster-info` (check only) | `package`/`get_url`/`pip` modules — all check-before-change |
| `helm` | `helm repo add/update` | no | `helm_repository` module + naturally idempotent CLI |
| `namespace` | no | yes (`k8s` module) | Declarative desired-state diff |
| `prometheus` | `helm upgrade --install --atomic` | no | `kubernetes.core.helm` release-state comparison |
| `grafana` | no | read-only (`k8s_info`, API health checks) | Read-only, nothing to converge |
| `loki` | `helm upgrade --install --atomic` | no | `kubernetes.core.helm` release-state comparison |
| `alloy` | `helm upgrade --install --atomic` | no | `kubernetes.core.helm` release-state comparison |
| `alertmanager` | no | yes (`k8s` module, Secret) | Declarative desired-state diff |
| `dashboards` | no | yes (`k8s` module, ConfigMaps) | Declarative desired-state diff |
| `alerts` | no | yes (`k8s` module, PrometheusRule) | Declarative desired-state diff |
| `verification` | no (reads `helm status`) | read-only | N/A — read-only role |
| `cleanup` | `helm uninstall` | yes (opt-in destructive) | Explicit `-e` flags gate destructive actions |

## Role Execution Order (from `playbooks/monitoring.yml`)

```
prerequisites → helm → namespace → prometheus → grafana → loki → alloy
→ alertmanager → dashboards → alerts → verification
```

This order matters:
- `prerequisites`/`helm` must run before anything touches Kubernetes.
- `namespace` must exist before any Helm release targets it.
- `prometheus` (the umbrella chart) runs before `grafana`'s post-install checks, since Grafana itself only exists after that chart installs.
- `loki` runs before `alloy`, since Alloy's push endpoint depends on Loki's release name.
- `dashboards`/`alerts` run after everything is up, since they attach to an already-running Prometheus/Grafana.
- `verification` always runs last.

## Running a Single Role

Every role is tagged with its own name plus context-specific aliases (see
each role's entry in `playbooks/monitoring.yml`). Examples:

```bash
# Re-render and re-apply only the alert rules after changing a threshold
ansible-playbook playbooks/monitoring.yml --tags alerts

# Re-check health without touching anything
ansible-playbook playbooks/monitoring.yml --tags verification

# Re-run only Prometheus stack (e.g. after a values change)
ansible-playbook playbooks/monitoring.yml --tags kube-prometheus-stack
```
