# Variables Reference

## Precedence (lowest to highest priority)

1. `ansible/group_vars/all.yml` — global defaults, apply everywhere unless overridden
2. `ansible/inventories/<env>/group_vars/all.yml` — environment-specific overrides (dev vs. production)
3. `ansible/host_vars/<hostname>.yml` — per-host overrides (rare in this project, since there's typically one Management VM per environment)
4. Role `defaults/main.yml` — role-local defaults for things that don't need central visibility (thresholds, toggles)
5. `-e` command-line extra-vars — highest priority, used for one-off overrides (e.g. `-e kube_prometheus_stack_chart_version=63.0.0` during a targeted upgrade)

## Full Variable Table (Global Defaults)

| Category | Variable | Default (v2) | Purpose |
|---|---|---|---|
| Namespace | `monitoring_namespace` | `monitoring` | Target namespace for the entire stack |
| Helm repos | `helm_repositories` | prometheus-community, grafana | Chart repos added by the `helm` role |
| Chart versions | `kube_prometheus_stack_chart_version` | `69.3.2` (was `62.7.0` in v1) | Field-confirmed working version on the real cluster — see `docs/CHANGELOG-v2.md` |
| Chart versions | `loki_chart_version` | `6.16.0` | Unchanged |
| Chart versions | `alloy_chart_version` | `0.12.0` | Unchanged |
| Storage | `storage_class_name` | `local-path` (was `ebs-sc` in v1) | Confirmed: no EBS CSI driver on the real cluster. Override to `ebs-sc` if that changes |
| Service exposure | `prometheus_service_type` / `_nodeport` | `NodePort` / `30090` | Confirmed: no working LoadBalancer/Ingress on the real cluster yet |
| Service exposure | `alertmanager_service_type` / `_nodeport` | `NodePort` / `30093` | Same reasoning |
| Service exposure | `grafana_service_type` / `_nodeport` | `NodePort` / `30300` (was `ClusterIP` in v1) | Same reasoning; port matches the teammate's validated deployment |
| Service exposure | `loki_service_type` / `_nodeport` | `NodePort` / `30100` | Same reasoning |
| Prometheus | `prometheus_retention` / `_retention_size` | `3d` / `1500MB` (was `15d` / `10GB`) | Reduced for Free Tier disk headroom — see `docs/CHANGELOG-v2.md` |
| Prometheus | `prometheus_storage_size` | `3Gi` (was `20Gi`) | Same reasoning |
| Prometheus | `prometheus_cpu_request/limit`, `_memory_request/limit` | `100m/500m`, `256Mi/512Mi` (was `500m/1`, `1Gi/2Gi`) | Sized for 1-vCPU/1GiB Free Tier nodes, not a generic "production" assumption |
| Alertmanager | `alertmanager_storage_size` | `1Gi` (was `2Gi`) | Trimmed for Free Tier headroom |
| Alertmanager | `alertmanager_slack_webhook_url`, `_smtp_password`, etc. | placeholders | **Must be Vault-encrypted in real use** — see below |
| Grafana | `grafana_admin_password` | placeholder | **Must be Vault-encrypted** |
| Grafana | `grafana_storage_size` | `1Gi` (was `5Gi`) | Trimmed for Free Tier headroom |
| Grafana | `grafana_ingress_enabled` / `_ingress_host` / `_ingress_class` | `false` | Flip to `true` once a working Ingress controller exists |
| Grafana | `grafana_dashboard_ids` | 3 curated dashboards | List consumed by the `dashboards` role |
| Loki | `loki_storage_size` | `5Gi` (was `20Gi`) | Trimmed for Free Tier headroom |
| Loki | `loki_retention_period` | `72h` (was `336h`/14 days) | Reduced for Free Tier disk headroom |
| Loki | `loki_ingestion_rate_mb` / `_ingestion_burst_size_mb` | `4` / `8` (was `8` / `16`) | Halved alongside the other Free Tier reductions |
| Alloy | `alloy_cpu_request/limit`, `_memory_request/limit` | `25m/150m`, `64Mi/128Mi` (was `100m/300m`, `128Mi/256Mi`) | Runs on every node as a DaemonSet — small per-pod footprint matters most here |
| Verification | `verification_fail_on_error` | `true` | Whether unhealthy state fails the play (good for CI gating) |
| Cleanup | `cleanup_delete_namespace` / `cleanup_delete_pvcs` | `false` | Safety defaults — must be explicitly overridden via `-e` |

Role-local variables (alert thresholds, per-role toggles) are documented in
each role's own `README.md` rather than duplicated here. For the full
reasoning behind every v1→v2 value change, see `docs/CHANGELOG-v2.md`.

## Secrets: Use Ansible Vault, Not Plaintext group_vars

Every credential-shaped variable in `group_vars/all.yml` (Grafana admin
password, Slack webhook, SMTP password) ships as an obvious placeholder
(`CHANGE_ME_VAULT_THIS`, `REPLACE/WITH/YOUR_WEBHOOK`). **Never replace these
placeholders directly in `group_vars/all.yml`** if that file is committed to
a public GitHub repo. Instead:

```bash
# One-time: create a vault-encrypted overrides file per environment
ansible-vault create ansible/inventories/production/group_vars/vault.yml
```

Inside it, put only the real secret values:
```yaml
grafana_admin_password: "real-strong-password"
alertmanager_slack_webhook_url: "https://hooks.slack.com/services/REAL/WEBHOOK/URL"
alertmanager_smtp_password: "real-app-password"
```

Then run playbooks with:
```bash
ansible-playbook playbooks/monitoring.yml --ask-vault-pass
```
or store the vault password in a file referenced by `ansible.cfg`'s
`vault_password_file` setting (keep that file itself outside git, e.g. in
`~/.vault_pass.txt` with `chmod 600`).

Ansible's variable precedence means `inventories/production/group_vars/vault.yml`
naturally overrides the plaintext placeholders in `group_vars/all.yml` —
no extra merging logic needed, just correct file placement.

## Overriding a Single Value for One Run

```bash
ansible-playbook playbooks/monitoring.yml -e prometheus_retention=30d
```
This takes priority over every group_vars file, useful for a one-off test
without editing any committed file.
