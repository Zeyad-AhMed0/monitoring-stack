# helm/ — Reference Values (Legacy / Manual-Mode)

These static values files are kept for reference and for anyone who wants to
run `helm install` manually without Ansible (e.g. quick local debugging).

**The source of truth for real deployments is now the Jinja2 templates
inside each Ansible role** (`ansible/roles/prometheus/templates/values.yaml.j2`,
`ansible/roles/loki/templates/values.yaml.j2`,
`ansible/roles/alloy/templates/values.yaml.j2`), rendered dynamically from
`ansible/group_vars/all.yml` and per-environment overrides.

If you edit a value, edit the corresponding Ansible variable, not the static
files in this folder — these are not consumed by any playbook.
