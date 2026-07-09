# Troubleshooting — Ansible Orchestration Layer

For Helm chart-level issues (PVC Pending, CrashLoopBackOff, datasource
errors, etc.), see the original monitoring repo's `docs/13-troubleshooting.md`
— that content is unchanged by this refactor. This document covers problems
specific to the Ansible layer itself.

## `kubernetes.core` module not found

**Symptom:** `ERROR! couldn't resolve module/action 'kubernetes.core.helm'`
```bash
ansible-galaxy collection install -r requirements.yml
```
The `prerequisites` role attempts this automatically but `ignore_errors: true`
is set on that task for sandboxed/CI environments — verify manually if roles
fail immediately on the first `kubernetes.core.*` task.

## `ModuleNotFoundError: No module named 'kubernetes'`

**Symptom:** Any `kubernetes.core.helm` or `kubernetes.core.k8s` task fails with a Python import error.
```bash
pip3 install --user kubernetes
```
The `prerequisites` role's pip task handles this — if it still fails, check
whether `ansible_python_interpreter` in your inventory points to the same
Python environment where you ran `pip install`.

## `ModuleNotFoundError: No module named 'yaml'`

**Symptom:** Same family of error as above but for `yaml` specifically, seen
on minimal Amazon Linux/CentOS EC2 images even after `pip install kubernetes`
succeeded (field-confirmed on the real cluster's Management VM).
```bash
sudo dnf install -y python3-yaml
# or: sudo yum install -y python3-yaml
```
The `prerequisites` role installs this explicitly via the OS package manager
(v2 change) rather than relying on pip's `kubernetes` package to pull in a
working PyYAML as a transitive dependency — that dependency resolution isn't
reliable across every base image.

## Grafana/Prometheus/Alertmanager/Loki Unreachable, No Ingress Configured

**Symptom:** `curl`/browser to a ClusterIP or expected Ingress hostname just hangs or refuses.
Confirmed on the real cluster: there is currently no working
LoadBalancer/Ingress-controller integration (no EBS CSI, no cloud-controller-
manager — kubeadm + Calico only). v2 defaults every service to `NodePort`
instead. Access via any node's public/private IP + the fixed port:
```
Grafana:      http://<node-ip>:30300
Prometheus:   http://<node-ip>:30090
Alertmanager: http://<node-ip>:30093
Loki:         http://<node-ip>:30100
```
Confirm the Security Group attached to your EC2 nodes allows inbound TCP on
these ports from your IP. If you later install a working Ingress controller,
flip `grafana_ingress_enabled: true` and set the relevant `*_service_type`
variables back to `ClusterIP`.

## node-exporter Missing From the Control-Plane Node

**Symptom:** `kubectl get pods -n monitoring -l app.kubernetes.io/name=prometheus-node-exporter -o wide` shows one fewer pod than `kubectl get nodes`, specifically missing on the control-plane node.
Confirmed on the real cluster: some kubeadm versions taint the control-plane
node with `node-role.kubernetes.io/master` instead of (or in addition to)
`node-role.kubernetes.io/control-plane`. v2 adds a toleration for both keys
in the `prometheus` and `alloy` roles' values templates — re-run
`ansible-playbook playbooks/monitoring.yml --tags prometheus,alloy` if you're
still on v1 templates and seeing this gap.

## Playbook Hangs on a Helm Task

**Symptom:** `helm upgrade --install ... --wait` task in `prometheus`/`loki`/`alloy` never completes.
This is Helm's own `--wait` behavior, not an Ansible bug — same root causes as
manual Helm usage (PVC stuck Pending, insufficient node resources). Open a
second terminal and run:
```bash
kubectl get events -n monitoring --sort-by='.lastTimestamp' | tail -20
kubectl get pods -n monitoring
```
Then Ctrl+C the playbook, fix the underlying issue, and re-run — the
`--atomic` flag means Helm has already rolled back any partial state, so
re-running is safe.

## `verification` Role Fails the Whole Playbook

**Symptom:** `monitoring.yml` completes every install step but fails at the end with an `assert`/`fail` from the `verification` role.
This is by design — `verification_fail_on_error: true` treats unhealthy pods
or unbound PVCs as a hard failure. The actual root cause is almost always in
the Helm-chart layer (see the original repo's troubleshooting doc), not in
Ansible itself. To temporarily downgrade this to a warning while you debug:
```bash
ansible-playbook playbooks/monitoring.yml -e verification_fail_on_error=false
```

## Variable Not Taking Effect

**Symptom:** You changed a value in `group_vars/all.yml` but the rendered chart values don't reflect it.
Check precedence — an environment-specific `inventories/<env>/group_vars/all.yml`
value always wins over the global `group_vars/all.yml` value. Confirm which
inventory you're actually running against:
```bash
ansible-playbook playbooks/monitoring.yml -i inventories/production/hosts.ini --list-hosts
ansible-inventory -i inventories/production/hosts.ini --list
```

## Vault Password Prompt Every Run Is Annoying

Store the password in a file (never commit it) and reference it in `ansible.cfg`:
```ini
[defaults]
vault_password_file = ~/.vault_pass.txt
```
```bash
chmod 600 ~/.vault_pass.txt
```

## Idempotency Check — Confirming a Re-run Is Safe

Run the install playbook twice in a row; the second run should report
`changed=0` for every Helm/k8s task (aside from `verification`'s read-only
debug output, which always runs):
```bash
ansible-playbook playbooks/monitoring.yml
ansible-playbook playbooks/monitoring.yml   # should show minimal/no changes
```
If the second run shows unexpected `changed` tasks, it usually means a
template is rendering non-deterministic content (e.g. a timestamp) — check
`templates/*.j2` files for anything that isn't a pure function of your
variables.
