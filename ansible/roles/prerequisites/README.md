# Role: prerequisites

## Purpose
Ensures the Management VM has everything Ansible and Helm need before any
other role runs: `kubectl`, `helm`, base CLI utilities, the Python
`kubernetes` library, and the `kubernetes.core` Ansible collection (used by
the `namespace`, `dashboards`, `alerts`, and `verification` roles).

It also fails fast with a clear message if no kubeconfig is present, instead
of letting a cryptic connection error surface three roles later.

## What it does NOT do
- Does not create or fetch the kubeconfig itself — that's a manual step from
  your teammate (see `docs/03-cluster-access.md`), since kubeconfig delivery
  is outside this repo's scope.
- Does not install the AWS CLI — not required for this stack unless you're
  doing manual EBS snapshot debugging (see the original monitoring repo's
  `docs/11-backup-restore.md`).

## Variables

| Variable | Default | Description |
|---|---|---|
| `prerequisites_kubectl_version` | `v1.30.0` | kubectl version to install — match your cluster's version |
| `prerequisites_required_packages` | see `defaults/main.yml` | Base CLI tools installed via the OS package manager |
| `prerequisites_check_python_kubernetes_lib` | `true` | Whether to install pip + kubernetes lib + collection (set false only if you've provisioned these another way) |

## Example

```yaml
- role: prerequisites
  vars:
    prerequisites_kubectl_version: "v1.29.5"
```
