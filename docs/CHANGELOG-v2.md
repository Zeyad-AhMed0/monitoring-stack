# Migration Guide — v1 → v2

This documents every change made to the Monitoring repository after
reviewing it against the real, running deployment on AWS (the teammate's
initial validation deployment). Nothing in the repository's architecture,
folder structure, roles, playbooks, documentation set, dashboards, alert
rules, or Alertmanager routing logic was removed or downgraded — every
change below is either a **compatibility fix** (required to work on the
real cluster) or a **Free Tier resource-sizing adjustment** (required to
avoid starving a 1 vCPU / 1GiB node).

## How to Read This Document

Each entry has a **Category** tag:
- **[COMPAT]** — required for the stack to actually work on the real cluster, confirmed by the teammate's deployment
- **[FREE-TIER]** — resource/retention sizing changed to fit AWS Free Tier constraints
- **[HARDENING]** — a reliability improvement discovered through the teammate's real-world deployment experience, not strictly required but adopted because it's field-tested

---

## 1. `kube-prometheus-stack` chart version: `62.7.0` → `69.3.2` — **[COMPAT]**

The teammate's deployment runs `69.3.2` successfully on the real kubeadm
cluster. `62.7.0` was never actually tested against this specific cluster's
Kubernetes version. Bumped to the field-confirmed version rather than
guessing forward blind.

**File changed:** `ansible/group_vars/all.yml`

## 2. Default StorageClass: `ebs-sc` → `local-path` — **[COMPAT]**

Inspecting the teammate's cluster-bootstrap roles (`k8s-control-plane`,
`k8s-workers`) confirmed: only Calico CNI is installed. No EBS CSI driver,
no cloud-controller-manager, no `StorageClass` object exists at all on the
real cluster. `ebs-sc` was always a guess pending confirmation — now
resolved: it doesn't exist, so `local-path` (Rancher's local-path-provisioner,
which the `04-cluster-validation.md` doc already documented as the fallback)
is now the default.

**Important:** the teammate's own Monitoring deployment currently runs with
**no persistent storage at all** (no PVC blocks in his values files) — this
repo deliberately does NOT adopt that. Running Prometheus/Loki/Grafana with
zero persistence means a single pod restart wipes all metrics/logs/dashboard
history. `local-path` is a genuine, low-cost improvement over what's
currently running, not a downgrade from some `ebs-sc` ideal that doesn't
exist on this cluster anyway.

**File changed:** `ansible/group_vars/all.yml`

## 3. Service exposure: added NodePort support, made it the default — **[COMPAT]**

Same root cause as #2 — no cloud-provider integration means
`Service type: LoadBalancer` and any Ingress controller relying on it simply
never gets an external address. The teammate's deployment uses `NodePort`
with fixed ports (30090/30300/30093/30100) and it works. v2 adds
`service.type`/`nodePort` blocks to the Prometheus, Alertmanager, Grafana,
and Loki gateway Helm values, defaulting to `NodePort` with the **same port
numbers** the teammate's deployment already uses — so both of you reach the
same URLs by convention.

Ingress support is NOT removed — `grafana_ingress_enabled: true` still works
exactly as before, for the day a real Ingress controller with working
LoadBalancer/NodePort-fallback integration is installed.

**Files changed:**
`ansible/group_vars/all.yml`,
`ansible/inventories/dev/group_vars/all.yml`,
`ansible/roles/prometheus/templates/values.yaml.j2`,
`ansible/roles/loki/templates/values.yaml.j2`

## 4. node-exporter / Alloy: added `node-role.kubernetes.io/master` toleration — **[COMPAT]**

The teammate's `prom-stack` role's rendered values explicitly tolerate both
`node-role.kubernetes.io/control-plane` AND `node-role.kubernetes.io/master`
— confirming this specific kubeadm version's control-plane taint uses (or
may use) the older `master` key. v1 only tolerated `control-plane`, meaning
node-exporter (and Alloy) could silently fail to schedule on the
control-plane node with no obvious error — you'd just be missing host
metrics/logs for that one node. Both tolerations are now present.

**Files changed:**
`ansible/roles/prometheus/templates/values.yaml.j2`,
`ansible/roles/alloy/templates/values.yaml.j2`

## 5. Added retry-based `kubectl wait` after every Helm install — **[HARDENING]**

The teammate's tasks use `wait: false` on the Helm module plus a separate,
explicit `kubectl wait pod --for=condition=Ready --all --timeout=300s` with
3 retries and a 30s delay between them. This is a real, field-tested
pattern — on a resource-constrained kubeadm cluster, Helm's own `--wait`
occasionally returns before every pod is genuinely serving (slow image
pulls on small instances, CRD-establishment lag for `PrometheusRule`, etc).

v2 does **not** remove `atomic: true, wait: true` from the Helm task (that
rollback-on-failure safety is still valuable and orthogonal to this) — it
adds the teammate's retry-based `kubectl wait` as a **supplementary**
verification step after the Helm task in all three Helm-installing roles
(`prometheus`, `loki`, `alloy`).

**Files changed:**
`ansible/roles/prometheus/tasks/main.yml`,
`ansible/roles/loki/tasks/main.yml`,
`ansible/roles/alloy/tasks/main.yml`

## 6. `prerequisites` role: explicit `python3-yaml` install — **[COMPAT]**

The teammate's playbook has an inline comment: `# ← fixes "No module named
yaml"`, with an explicit `python3-yaml` package install before any
`kubernetes.core.*` task runs. This is a real, documented failure mode on
minimal Amazon Linux/CentOS images — pip's `kubernetes` package doesn't
reliably pull in a working PyYAML as a transitive dependency on every base
image. Adopted verbatim as an explicit OS-package-manager install.

**File changed:** `ansible/roles/prerequisites/tasks/main.yml`

## 7. Resource requests/limits reduced across the board — **[FREE-TIER]**

v1's resource sizing assumed a more generously-sized node than AWS Free
Tier actually provides (t2.micro/t3.micro: 1 vCPU, 1GiB RAM). The original
Prometheus alone (`1Gi` request / `2Gi` limit) would leave close to nothing
for kubelet, kube-proxy, CoreDNS, and every other component sharing that
same 1GiB node. Every component's requests/limits were reduced — see the
table in `docs/05-variables.md` for exact before/after numbers per
component (Prometheus, Alertmanager, Grafana, Loki, Alloy).

This is NOT a change forced by the teammate's deployment (his sizing wasn't
inspected in detail for this reason) — it's an independent Free Tier
requirement from this task, applied on top of the compatibility fixes above.

**File changed:** `ansible/group_vars/all.yml`

## 8. Retention windows shortened — **[FREE-TIER]**

Prometheus retention `15d`→`3d` (production: `5d`), Loki retention
`336h`(14d)→`72h`(3d) (production: `120h`/5d). Longer retention directly
means larger PVCs, and AWS Free Tier's EBS allowance (~30GB total across
the whole account, shared with the cluster's own root volumes) doesn't
comfortably fit the v1 numbers (`20Gi` Prometheus + `20Gi` Loki alone would
already consume most of that budget before counting anything else).

**Files changed:**
`ansible/group_vars/all.yml`,
`ansible/inventories/production/group_vars/all.yml`,
`ansible/inventories/dev/group_vars/all.yml`

## 9. Dev environment: added distinct NodePorts

Not a change driven by the teammate's deployment — an independent
correctness fix found while implementing #3. `NodePort` is a cluster-wide
resource, not namespace-scoped. If `dev` (`monitoring-dev` namespace) is
ever deployed to the same physical cluster alongside a running `production`
stack, reusing the same ports would fail with a port-already-allocated
error. Dev now uses 30190/30193/30200/30400 instead of production's
30090/30093/30100/30300.

**File changed:** `ansible/inventories/dev/group_vars/all.yml`

---

## What Was Deliberately NOT Adopted From the Teammate's Deployment

| Teammate's choice | Why it was NOT adopted |
|---|---|
| `grafana/loki-stack` chart (bundles Loki+Promtail) instead of separate `grafana/loki` + `grafana/alloy` charts | Works, but is Grafana Labs' older, now-legacy combo chart. The separate-chart approach this repo already uses is the current recommended path and is objectively not worse — no compatibility reason forces a downgrade to the older chart. |
| No PVCs / no persistence at all | A real data-loss risk, not a best practice — see #2 above. This repo keeps persistence, just on `local-path` instead of the unavailable `ebs-sc`. |
| Plaintext `admin123` Grafana password in defaults | This repo already handles this correctly via a Vault-flagged placeholder — no reason to regress. |
| No custom `PrometheusRule` alert rules, no dashboard auto-import, no configured Alertmanager receivers | These don't exist in the teammate's deployment at all (it was a minimal smoke-test deployment, not the final Monitoring implementation) — nothing to compare against; this repo's existing `alerts`, `dashboards`, and `alertmanager` roles are simply more complete and are kept as-is. |
| Raw `kubectl create namespace` with manual `failed_when` logic | This repo's `kubernetes.core.k8s`-based `namespace` role is already more idiomatic/idempotent — no reason to regress. |
| AWS dynamic inventory (`amazon.aws.aws_ec2`) for cluster-node discovery | Out of scope — that inventory plugin discovers EC2 instances to bootstrap the cluster itself, which is the teammate's responsibility, not this Monitoring-only repo's. |

---

## Nothing Else Changed

Every role's `README.md`, every doc in `docs/` not explicitly listed above,
the `alerts`, `dashboards`, `alertmanager`, `verification`, `cleanup`, and
`namespace` roles' task logic, all four playbooks' structure, and the
overall repository layout are byte-for-byte unchanged from v1. Comments
already present in every edited file were preserved; new comments were
added alongside them, not in place of them.
