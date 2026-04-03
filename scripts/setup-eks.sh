#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TF_DIR="$PROJECT_DIR/terraform"
K8S_DIR="$PROJECT_DIR/k8s"

echo "=== Trulieve Network Demo: EKS Setup ==="

# ---------------------------------------------------------------
# 1. Terraform: provision AWS infrastructure
# ---------------------------------------------------------------
echo ""
echo "--- Step 1: Provisioning AWS infrastructure with Terraform ---"
cd "$TF_DIR"
terraform init
terraform apply -auto-approve

# Extract outputs
AWS_REGION=$(terraform output -raw aws_region)
EKS_CLUSTER_NAME=$(terraform output -raw eks_cluster_name)
ECR_REPO_URI=$(terraform output -raw ecr_log_generator_url)
OBSERVE_COLLECTION_ENDPOINT=$(terraform output -raw observe_collection_endpoint)
OBSERVE_INGEST_TOKEN=$(terraform output -raw observe_ingest_token)

echo "  Region:     $AWS_REGION"
echo "  EKS:        $EKS_CLUSTER_NAME"
echo "  ECR:        $ECR_REPO_URI"

# ---------------------------------------------------------------
# 2. Build and push Docker image
# ---------------------------------------------------------------
echo ""
echo "--- Step 2: Building and pushing Docker image ---"
"$SCRIPT_DIR/build-and-push.sh" "$ECR_REPO_URI"

# ---------------------------------------------------------------
# 3. Configure kubectl
# ---------------------------------------------------------------
echo ""
echo "--- Step 3: Configuring kubectl ---"
aws eks update-kubeconfig --region "$AWS_REGION" --name "$EKS_CLUSTER_NAME"

# ---------------------------------------------------------------
# 4. Install Observe Agent
# ---------------------------------------------------------------
echo ""
echo "--- Step 4: Installing Observe Agent ---"
helm repo add observe https://observeinc.github.io/helm-charts 2>/dev/null || true
helm repo update observe

kubectl create namespace observe 2>/dev/null || true
kubectl -n observe create secret generic agent-credentials \
  --from-literal=OBSERVE_TOKEN="$OBSERVE_INGEST_TOKEN" \
  --dry-run=client -o yaml | kubectl apply -f -

# Label and annotate the secret for Helm management
kubectl -n observe label secret agent-credentials \
  app.kubernetes.io/managed-by=Helm --overwrite
kubectl -n observe annotate secret agent-credentials \
  meta.helm.sh/release-name=observe-agent \
  meta.helm.sh/release-namespace=observe --overwrite

helm upgrade --install observe-agent observe/agent \
  -n observe \
  --set "observe.collectionEndpoint.value=$OBSERVE_COLLECTION_ENDPOINT" \
  --set "cluster.name=trulieve-demo" \
  --set "node.containers.logs.enabled=true" \
  --set "node.forwarder.enabled=true" \
  --set "node.forwarder.metrics.outputFormat=otel"

# ---------------------------------------------------------------
# 5. Deploy K8s manifests
# ---------------------------------------------------------------
echo ""
echo "--- Step 5: Deploying Trulieve demo generators ---"
kubectl apply -f "$K8S_DIR/namespace.yaml"
kubectl apply -f "$K8S_DIR/fault-config.yaml"

# Substitute ECR URI and apply generators
sed "s|REPLACE_ECR_URI|$ECR_REPO_URI|g" "$K8S_DIR/generators.yaml" | kubectl apply -f -

# ---------------------------------------------------------------
# 6. Verify
# ---------------------------------------------------------------
echo ""
echo "--- Step 6: Verifying deployment ---"
echo ""
echo "Observe Agent pods:"
kubectl get pods -n observe -l app.kubernetes.io/name=agent
echo ""
echo "Generator pods:"
kubectl get pods -n trulieve-demo
echo ""
echo "Waiting for generator pods to start..."
kubectl wait --for=condition=ready pod -l app=trulieve-facility-generator -n trulieve-demo --timeout=120s 2>/dev/null || true
echo ""
echo "Sample logs from TPA-001:"
kubectl logs -n trulieve-demo -l facility-id=TPA-001 --tail=5 2>/dev/null || echo "(pods may still be starting)"

echo ""
echo "=== Setup complete! ==="
echo "  Next: cd terraform/observe && terraform init && terraform apply"
