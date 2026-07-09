# Execution Flow — `ansible-playbook playbooks/monitoring.yml`

Step-by-step of everything that happens, in order, when you run:

```bash
cd ansible
ansible-playbook -i inventories/production/hosts.ini playbooks/monitoring.yml
```

## Step 0 — Ansible Startup
1. Ansible reads `ansible.cfg` → finds `roles_path = roles`.
2. Loads inventory from `-i inventories/production/hosts.ini` → resolves the `management` host group.
3. Loads variables in precedence order: `group_vars/all.yml` (global defaults) → `inventories/production/group_vars/all.yml` (environment overrides) → any `host_vars/<host>.yml` → any `-e` extra-vars from the command line.
4. Connects to the target host (in this project's default setup, `ansible_connection=local`, since the playbook runs directly on the Management VM that already has `kubectl`/`helm` access).

## Step 1 — `prerequisites` role
1. Installs base OS packages (`git`, `curl`, `jq`, etc.) via `dnf` — skipped if already present.
2. Checks installed `kubectl` version; installs/updates only if missing or mismatched.
3. Checks for `helm`; installs via official script only if missing.
4. Ensures `pip` and the Python `kubernetes` library are present (required by every `kubernetes.core.*` module used in later roles).
5. Verifies a kubeconfig exists at `~/.kube/config` — **fails immediately with a clear message** if not, rather than letting a cryptic connection error surface three roles later.
6. Runs `kubectl cluster-info` as a final connectivity confirmation.

## Step 2 — `helm` role
1. Runs `helm repo add prometheus-community ...` and `helm repo add grafana ...` (idempotent — no-op if already added with the same URL).
2. Runs `helm repo update` to refresh local chart indexes.

## Step 3 — `namespace` role
1. Applies a `Namespace` object (`monitoring` by default) with labels, via `kubernetes.core.k8s`. If it already exists, this is a no-op diff.

## Step 4 — `prometheus` role
1. Renders `templates/values.yaml.j2` using every relevant variable (`storage_class_name`, `prometheus_retention`, `grafana_admin_password`, etc.) to `/tmp/kps-values-production.yaml`.
2. Runs `helm upgrade --install kps prometheus-community/kube-prometheus-stack -f /tmp/kps-values-production.yaml --atomic --wait` — this single Helm release deploys Prometheus, Alertmanager (base), Grafana (base), node-exporter, and kube-state-metrics.
3. Waits (via Helm's own `--wait`) until all deployed objects report Ready before considering the role complete.

## Step 5 — `grafana` role
1. Polls `kubernetes.core.k8s_info` until the Grafana pod reports `Running`.
2. Temporarily port-forwards Grafana and calls its API to check both the Prometheus and Loki datasource health endpoints — **at this point in Step 5, Loki isn't installed yet**, so the Loki datasource check is expected to report unhealthy here; that's fine, it's re-verified for real in Step 10 (`verification` role) after Loki exists.

## Step 6 — `loki` role
1. Renders Loki's `values.yaml.j2` to `/tmp/loki-values-production.yaml`.
2. Runs `helm upgrade --install loki grafana/loki -f ... --atomic --wait`.
3. Attempts an HTTP check against Loki's `/ready` endpoint (best-effort, since DNS resolution from the Management VM depends on network setup — the `--wait` flag on the Helm task already confirmed real pod readiness).

## Step 7 — `alloy` role
1. Renders Alloy's pipeline config (the River-language block wiring `discovery.kubernetes` → `loki.write`) into `values.yaml.j2`, using `loki_release_name` to build the correct push URL.
2. Runs `helm upgrade --install alloy grafana/alloy -f ... --atomic --wait`.
3. Counts Alloy pods vs. cluster nodes and prints a warning if they don't match (usually a missing control-plane toleration).

## Step 8 — `alertmanager` role
1. Renders `alertmanager.yaml.j2` (routing tree, receivers, inhibit rules) using variables that should be Vault-encrypted in real use.
2. Applies it as a `Secret` named `alertmanager-kps-kube-prometheus-stack-alertmanager` via `kubernetes.core.k8s` — **not** through Helm, since Alertmanager hot-reloads config from this Secret without needing a chart upgrade.

## Step 9 — `dashboards` and `alerts` roles
1. `dashboards`: downloads each dashboard JSON from grafana.com and applies it as a `grafana_dashboard=1`-labeled ConfigMap — picked up automatically by the sidecar container the `prometheus` role's values already enabled.
2. `alerts`: renders and applies the `PrometheusRule` CRD containing every custom alert (CPU, memory, disk, crash-loop, OOMKill, monitoring-stack self-health).

## Step 10 — `verification` role
1. Re-checks everything end-to-end: namespace exists, all pods `Running`/`Succeeded`, all PVCs `Bound`, Services/Ingress present, every Helm release's `helm status` is `deployed`, and the last 20 cluster events for the namespace.
2. If `verification_fail_on_error: true` (the default), the entire playbook run fails loudly if anything is unhealthy — this is what makes the playbook safe to wire into a CI pipeline as a deployment gate.

## End State
After a successful run, you have the exact same running stack the manual-Helm-commands version of this repo produced — Prometheus, Grafana (with Loki+Prometheus datasources and dashboards loaded), Loki, Alloy, Alertmanager (routing configured) — but every value came from version-controlled variables, every step is idempotent, and the whole thing is one command instead of a dozen manual `helm install`/`kubectl apply` calls typed in the right order.
