#!/usr/bin/env bash
# ============================================================================
# bootstrap-ansible.sh — Installs Ansible + required collections on the
# CentOS Management VM. Run this BEFORE any ansible-playbook command.
# (kubectl/helm/aws-cli themselves are handled by the `prerequisites` role,
# not this script — this script only gets Ansible itself working.)
# ============================================================================
set -euo pipefail

echo "==> Installing EPEL and Ansible"
sudo dnf install -y epel-release
sudo dnf install -y ansible python3-pip

echo "==> Installing Python kubernetes library (required by kubernetes.core modules)"
pip3 install --user kubernetes

echo "==> Installing required Ansible collections"
cd "$(dirname "$0")/../ansible"
ansible-galaxy collection install -r requirements.yml

echo "==> Verification"
ansible --version
ansible-galaxy collection list | grep -E "kubernetes.core|community.general"

echo ""
echo "Done. Next steps:"
echo "  1. Place your cluster's kubeconfig at ~/.kube/config"
echo "  2. cd ansible && ansible-playbook -i inventories/production/hosts.ini playbooks/monitoring.yml --check"
