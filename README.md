# Monitoring Stack — Ansible-Orchestrated Deployment

Enterprise-style refactor of the Kubernetes Monitoring & Observability
deployment: **Ansible orchestrates, Helm deploys, Kubernetes runs it.**
Helm is never replaced — every application (Prometheus, Grafana,
Alertmanager, Loki, Alloy) is still installed via its official Helm chart.
Ansible's job is to make that repeatable, idempotent, variable-driven, and
environment-aware (dev vs. production) instead of a sequence of manually
typed `helm install` commands.

```
Management VM → Ansible Playbooks → Ansible Roles → Helm → Kubernetes Cluster
```

> **v2 update:** this repo was reviewed against the teammate's real,
> validated deployment on the live AWS cluster and updated for compatibility
> (chart versions, StorageClass, NodePort access, tolerations) and AWS Free
> Tier resource sizing. See `docs/CHANGELOG-v2.md` for exactly what changed
> and why — nothing was removed or downgraded.

## Repository Structure

```
monitoring-stack/
├── ansible/
│   ├── ansible.cfg
│   ├── requirements.yml            # kubernetes.core, community.general collections
│   ├── inventories/
│   │   ├── dev/
│   │   │   ├── hosts.ini
│   │   │   └── group_vars/all.yml  # dev overrides (smaller retention, local-path storage)
│   │   └── production/
│   │       ├── hosts.ini
│   │       └── group_vars/all.yml  # production overrides (real retention, EBS storage)
│   ├── group_vars/all.yml          # global defaults, every configurable value
│   ├── host_vars/                  # per-host overrides (rarely needed)
│   ├── playbooks/
│   │   ├── monitoring.yml          # full install/reconcile
│   │   ├── upgrade.yml             # safe, atomic Helm upgrades
│   │   ├── uninstall.yml           # confirmation-gated teardown
│   │   └── verify.yml              # read-only health check
│   └── roles/
│       ├── prerequisites/          # kubectl, helm, python deps on the Management VM
│       ├── helm/                   # helm repo add/update
│       ├── namespace/              # monitoring namespace
│       ├── prometheus/             # kube-prometheus-stack Helm release
│       ├── grafana/                # post-install readiness + datasource health
│       ├── loki/                   # Loki Helm release
│       ├── alloy/                  # Grafana Alloy Helm release
│       ├── alertmanager/           # routing config as a Secret
│       ├── dashboards/             # dashboard ConfigMaps
│       ├── alerts/                 # PrometheusRule CRD
│       ├── verification/           # end-to-end read-only health check
│       └── cleanup/                # reverse-order Helm uninstall
├── helm/                           # reference values files (source of truth lives in role templates now)
├── docs/
│   ├── 01-architecture.md
│   ├── 02-execution-flow.md
│   ├── 03-roles-reference.md
│   ├── 04-ansible-helm-interaction.md
│   ├── 05-variables.md
│   └── 06-troubleshooting.md
├── scripts/
│   └── bootstrap-ansible.sh        # installs Ansible itself on the Management VM
└── README.md
```

## Prerequisites

- CentOS Management VM with kubeconfig already placed at `~/.kube/config`
- Cluster: self-managed Kubernetes via `kubeadm` on EC2 (see `docs/01-architecture.md` for the storage/ingress implications of this)

## Quick Start

```bash
./scripts/bootstrap-ansible.sh          # installs Ansible + collections on the Management VM
cd ansible
ansible-galaxy collection install -r requirements.yml

# Dry-run friendly first look at what would change:
ansible-playbook -i inventories/production/hosts.ini playbooks/monitoring.yml --check

# Real deployment:
ansible-playbook -i inventories/production/hosts.ini playbooks/monitoring.yml
```

## Common Operations

| Task | Command |
|---|---|
| Full install/reconcile | `ansible-playbook playbooks/monitoring.yml` |
| Upgrade all charts to pinned versions | `ansible-playbook playbooks/upgrade.yml` |
| Upgrade just Prometheus stack to a new version | `ansible-playbook playbooks/upgrade.yml --tags kube-prometheus-stack -e kube_prometheus_stack_chart_version=63.0.0` |
| Health check only, no changes | `ansible-playbook playbooks/verify.yml` |
| Re-apply only alert rules after a threshold change | `ansible-playbook playbooks/monitoring.yml --tags alerts` |
| Full teardown (destructive, confirmation required) | `ansible-playbook playbooks/uninstall.yml -e cleanup_delete_namespace=true -e cleanup_delete_pvcs=true` |
| Deploy against the dev environment instead | `ansible-playbook -i inventories/dev/hosts.ini playbooks/monitoring.yml` |

## Idempotency

Every role is safe to re-run:
- Helm releases use `kubernetes.core.helm` with `atomic: true` — compares desired vs. deployed state, only changes what drifted, auto-rolls-back on failure.
- Namespace/Secret/ConfigMap/PrometheusRule use `kubernetes.core.k8s` — declarative state, diffs against the live cluster.
- `prerequisites` tooling installs check current state before acting.

Running `ansible-playbook playbooks/monitoring.yml` twice in a row with no
variable changes should report `changed=0` on the second run (aside from
`verification`'s informational output, which always runs). See
`docs/06-troubleshooting.md#idempotency-check` if that's not what you observe.

## Security Note

Every secret-shaped variable (`grafana_admin_password`,
`alertmanager_slack_webhook_url`, `alertmanager_smtp_password`) ships as an
obvious placeholder in `group_vars/all.yml`. **Do not replace these directly
in a committed file.** Use Ansible Vault — see `docs/05-variables.md` for
the exact commands.

## Relationship to the Original (Manual-Helm) Repo

This project produces the exact same running stack as the original
`monitoring-observability-stack` repo (manual `helm install` commands
documented phase-by-phase). Nothing about the architecture, log/metrics
flow, or chart choices changed — only how you deploy it. See
`docs/01-architecture.md` for what's new here and what's unchanged.
