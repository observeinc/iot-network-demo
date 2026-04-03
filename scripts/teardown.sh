#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TF_DIR="$PROJECT_DIR/terraform"
K8S_DIR="$PROJECT_DIR/k8s"

echo "=== Trulieve Network Demo: Teardown ==="

# ---------------------------------------------------------------
# 1. Delete K8s resources
# ---------------------------------------------------------------
echo ""
echo "--- Step 1: Removing K8s resources ---"
kubectl delete -f "$K8S_DIR/generators.yaml" 2>/dev/null || true
kubectl delete -f "$K8S_DIR/fault-config.yaml" 2>/dev/null || true
kubectl delete -f "$K8S_DIR/namespace.yaml" 2>/dev/null || true

# ---------------------------------------------------------------
# 2. Uninstall Observe Agent
# ---------------------------------------------------------------
echo ""
echo "--- Step 2: Uninstalling Observe Agent ---"
helm uninstall observe-agent -n observe 2>/dev/null || true
kubectl delete secret agent-credentials -n observe 2>/dev/null || true
kubectl delete namespace observe 2>/dev/null || true

# ---------------------------------------------------------------
# 3. Destroy Observe Terraform (if applied)
# ---------------------------------------------------------------
echo ""
echo "--- Step 3: Destroying Observe Terraform resources ---"
cd "$TF_DIR/observe"
terraform destroy -auto-approve 2>/dev/null || true

# ---------------------------------------------------------------
# 4. Destroy AWS infrastructure
# ---------------------------------------------------------------
echo ""
echo "--- Step 4: Destroying AWS infrastructure ---"
cd "$TF_DIR"
terraform destroy -auto-approve

echo ""
echo "=== Teardown complete! ==="
