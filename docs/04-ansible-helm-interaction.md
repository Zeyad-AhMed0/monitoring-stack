# How Ansible Interacts with Helm, and How Helm Interacts with Kubernetes

## The Chain

```
Ansible role task
      │
      │  kubernetes.core.helm  (Ansible module — a thin, idempotent wrapper)
      ▼
   Helm binary (installed by the `prerequisites` role)
      │
      │  Helm renders the chart's Go templates using the values you passed,
      │  producing final Kubernetes manifests (Deployments, StatefulSets,
      │  Services, ConfigMaps, Secrets, etc.)
      ▼
   Kubernetes API Server
      │
      │  API server validates, persists to etcd, schedules Pods
      ▼
   Running Pods/Containers on EC2 worker nodes
```

## Why `kubernetes.core.helm` Instead of Shelling Out to `helm install`

Both approaches technically work, but the Ansible module is preferred here because:

1. **True idempotency check.** `kubernetes.core.helm` compares the *rendered* manifest of the requested chart+values against the *currently deployed* release before deciding whether to act. A raw `ansible.builtin.command: helm install ...` task would either always report `changed` (since `command` doesn't know how to diff) or require brittle `creates`/`changed_when` hacks.
2. **Structured return data.** The module returns `status.status` (`deployed`, `failed`, `pending-upgrade`, etc.) as a real Ansible fact you can branch on — a shell wrapper only gives you exit code + raw stdout.
3. **Still 100% Helm underneath.** The module does not reimplement Helm's logic — it invokes the same Helm SDK operations (`helm upgrade --install`, `helm uninstall`) that the CLI does. Nothing about how Helm renders charts or talks to Kubernetes changes; Ansible is strictly the orchestration/idempotency layer on top.

## Where Ansible Talks to Kubernetes WITHOUT Helm

Four things are managed via `kubernetes.core.k8s` directly, not through any
Helm values:

| Object | Role | Why not a Helm value |
|---|---|---|
| `Namespace` | `namespace` | Must exist before ANY Helm release targets it — can't be "a value" of a chart that hasn't run yet |
| Alertmanager routing `Secret` | `alertmanager` | Alertmanager hot-reloads config from this Secret at runtime; forcing it through `helm upgrade` every time you change a Slack channel would trigger an unrelated Prometheus/Grafana redeploy |
| Dashboard `ConfigMap`s | `dashboards` | Grafana's sidecar auto-loads any correctly-labeled ConfigMap in the namespace — these are meant to be independent, addable/removable objects, not baked into one chart's values |
| `PrometheusRule` CRD | `alerts` | A CRD is itself a Kubernetes object type (installed by the `kube-prometheus-stack` chart's CRD bundle) — alert rules are data for that CRD, not a value the chart template consumes |

This is not "replacing Helm" — none of these four objects are things the
`kube-prometheus-stack`, `loki`, or `alloy` charts template internally as
part of their own release. They're genuinely separate Kubernetes resources
that happen to interact with what Helm deployed.

## What Never Happens in This Project

- Ansible never generates a raw Deployment/StatefulSet/DaemonSet YAML for Prometheus, Grafana, Loki, or Alloy — those come exclusively from their Helm charts.
- Ansible never calls `kubectl apply -f` on anything Helm already owns as part of a release — mixing manual `kubectl apply` with Helm-managed objects causes drift that `helm upgrade` will fight with on the next run.
- Ansible never skips the rendered-values-file step to pass `--set` flags inline for complex config — every value flows through a Jinja2 template (`values.yaml.j2`) so the full effective configuration is always visible in one rendered file (`/tmp/kps-values-<env>.yaml`) for debugging, rather than scattered across dozens of `--set` arguments.
