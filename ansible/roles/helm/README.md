# Role: helm

## Purpose
Adds and updates the Helm chart repositories required by every other role
(`prometheus-community` and `grafana`). This is the single place where
`helm repo add`/`helm repo update` happens — keeping repo management
separate from chart installation (which lives in each application role)
avoids duplicated `helm repo add` calls scattered across the project.

## Requires
The `kubernetes.core` Ansible collection (installed by the `prerequisites`
role) for the `helm_repository` module. Falls back internally to the
`helm repo update` CLI command since there's no dedicated "update" module.

## Variables

| Variable | Default | Description |
|---|---|---|
| `helm_repositories` | defined in `group_vars/all.yml` | List of `{name, url}` dicts for every chart repo used |
| `helm_repo_update_always` | `true` | Always refresh the local index, even if no repo was newly added (recommended — chart versions inside an existing repo change over time) |

## Example

```yaml
- role: helm
```
No overrides needed in normal use — repo list is centralized in `group_vars/all.yml`.
