# Role: alertmanager

## Purpose
Renders Alertmanager's routing tree (receivers, routes, inhibit rules) from
centralized variables and applies it as the Secret the `kube-prometheus-stack`
chart's Alertmanager expects, by convention named
`alertmanager-<release>-kube-prometheus-stack-alertmanager`.

## Why a Secret, not a Helm value
Alertmanager reads its config directly from the mounted Secret and
hot-reloads on change — updating it via `kubernetes.core.k8s` is faster and
doesn't trigger an unrelated Prometheus/Grafana Helm upgrade just to change
a Slack channel or add a receiver.

## Security Note — Use Ansible Vault
Every `alertmanager_slack_webhook_url`, `alertmanager_smtp_password`, etc.
default in `group_vars/all.yml` is a placeholder. In real use, override
these in a vault-encrypted file:

```bash
ansible-vault create ansible/group_vars/production/vault.yml
# inside: alertmanager_smtp_password: "real-app-password"
ansible-playbook playbooks/monitoring.yml --ask-vault-pass
```

Never commit real webhook URLs or SMTP credentials in plaintext.

## Variables

| Variable | Default | Description |
|---|---|---|
| `alertmanager_slack_webhook_url` | placeholder | Slack Incoming Webhook URL — vault this |
| `alertmanager_group_wait` / `_group_interval` / `_repeat_interval` | `30s` / `5m` / `4h` | Notification batching/repeat behavior |
| `alertmanager_telegram_bridge_url` | placeholder | Alertmanager has no native Telegram receiver — routes through a small webhook bridge |

## Example

```yaml
- role: alertmanager
  vars:
    alertmanager_repeat_interval: "1h"
```
