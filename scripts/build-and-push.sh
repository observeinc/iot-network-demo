#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

# ECR repo URI can be passed as argument or constructed from AWS context
ECR_REPO_URI="${1:-}"

if [ -z "$ECR_REPO_URI" ]; then
  AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
  AWS_REGION=$(aws configure get region || echo "us-east-1")
  PROJECT_NAME="trulieve-demo"
  ECR_REPO_URI="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${PROJECT_NAME}/log-generator"
  echo "Constructed ECR URI: $ECR_REPO_URI"
fi

# Extract registry base and region from the URI
ECR_REGISTRY=$(echo "$ECR_REPO_URI" | cut -d'/' -f1)
AWS_REGION=$(echo "$ECR_REGISTRY" | sed 's/.*\.ecr\.\(.*\)\.amazonaws\.com/\1/')

echo "Logging into ECR: $ECR_REGISTRY (region: $AWS_REGION)"
aws ecr get-login-password --region "$AWS_REGION" | \
  docker login --username AWS --password-stdin "$ECR_REGISTRY"

echo "Building and pushing image: $ECR_REPO_URI:latest"
docker buildx build \
  --platform linux/amd64 \
  -t "$ECR_REPO_URI:latest" \
  --push \
  "$PROJECT_DIR/docker/log-generator/"

echo "Image pushed successfully: $ECR_REPO_URI:latest"
