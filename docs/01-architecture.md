# Architecture — Ansible-Orchestrated Monitoring Stack

## 1. Layering

```
                    Management VM (CentOS)
                            │
                            ▼
                  ansible-playbook playbooks/monitoring.yml
                            │
                            ▼
        ┌───────────────────────────────────────────────┐
        │                Ansible Roles                   │
        │  prerequisites → helm → namespace →             │
        │  prometheus → grafana → loki → alloy →          │
        │  alertmanager → dashboards → alerts →           │
        │  verification                                    │
        └───────────────────────────────────────────────┘
                            │
              each role calls kubernetes.core.helm
              or kubernetes.core.k8s underneath
                            │
                            ▼
                          Helm
              (helm repo add/update, helm install/
               upgrade --atomic, helm uninstall)
                            │
                            ▼
                  Kubernetes API Server
                            │
                            ▼
       Prometheus / Grafana / Alertmanager / Loki / Alloy
       / node-exporter / kube-state-metrics running as
       Pods, Deployments, StatefulSets, DaemonSets
```

**Critical principle:** Ansible never talks to the Kubernetes API to create
application workloads directly with raw manifests for anything Helm already
owns (Prometheus, Grafana, Alertmanager base install, Loki, Alloy). Those
stay exactly as Helm releases — Ansible's job is to call `helm install`/
`helm upgrade` with the right, centrally-managed values every time, not to
reimplement what the charts already do.

Ansible DOES use `kubernetes.core.k8s` directly for objects that are
independent of any chart's lifecycle: the Namespace, the Alertmanager
routing Secret, dashboard ConfigMaps, and the custom PrometheusRule — none
of these are chart-templated resources, so managing them as plain
Kubernetes objects (not fake Helm values) is the correct layering, not a
violation of "never replace Helm."

## 2. Why Ansible Roles Map 1:1 to This List, Not to Something Else

| Role | Helm release it owns (if any) | Why it's separate |
|---|---|---|
| `prerequisites` | none | Tooling-only, runs before any Kubernetes interaction |
| `helm` | none (manages `helm repo add/update`) | Repo management is orthogonal to any single chart |
| `namespace` | none (`kubernetes.core.k8s`) | Namespace must exist before any Helm install targets it |
| `prometheus` | `kube-prometheus-stack` | Owns the umbrella chart install (Prometheus+Alertmanager+Grafana-base+node-exporter+kube-state-metrics) |
| `grafana` | none (post-install checks only) | Separates "did Helm apply" from "is Grafana actually healthy" |
| `loki` | `loki` | Independent chart, independent lifecycle/versioning |
| `alloy` | `alloy` | Independent chart; depends on Loki being reachable |
| `alertmanager` | none (`kubernetes.core.k8s` Secret) | Routing config isn't a chart value — a Secret hot-reload avoids unrelated Helm upgrades |
| `dashboards` | none (`kubernetes.core.k8s` ConfigMaps) | Dashboards are independent objects picked up by the chart's sidecar |
| `alerts` | none (`kubernetes.core.k8s` PrometheusRule CRD) | Alert rules are a CRD, not a chart value |
| `verification` | none (read-only) | Cross-cutting health check across everything above |
| `cleanup` | uninstalls all of the above | Reverse-dependency-order teardown |

## 3. Data Flow Stays Identical to the Original Repo

This refactor changes **how you deploy**, not **what gets deployed** or
**how components talk to each other**. The metrics-pull / logs-push
architecture, Prometheus↔Alertmanager↔notification-channel flow, and
Alloy→Loki log pipeline are unchanged — see the original monitoring repo's
`docs/01-architecture.md` for that diagram. This document covers only the
new orchestration layer sitting on top.
