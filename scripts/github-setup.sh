#!/usr/bin/env bash
# AI DISCLOSURE: Adapted from my Lab 9 one-line gh loop with help from Claude (Anthropic, 2026).
# Sets GitHub Actions secrets and variables in all 9 component repositories.
#
# Usage (Git Bash, after "gh auth login"):
#   bash scripts/github-setup.sh docker   # DOCKER_USERNAME + DOCKER_PASSWORD + variables, removes old KUBE_CONFIG_DATA
#   bash scripts/github-setup.sh kube     # KUBE_CONFIG_DATA (only AFTER the AKS cluster and the app exist)
#   bash scripts/github-setup.sh run      # start every pipeline once (button "Run workflow")
#   bash scripts/github-setup.sh status   # last run of every pipeline
#
# The Docker Hub token is read from ~/bestbuy-secrets/docker-token.txt (never typed on screen).
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/config.sh

# repository | image name | kind | kubernetes object name | container name
COMPONENTS="
store-front-L8|store-front|deployment|store-front|store-front
store-admin-L8|store-admin|deployment|store-admin|store-admin
order-service-L8|order-service|deployment|order-service|order-service
makeline-service-L8|makeline-service|deployment|makeline-service|makeline-service
product-service-L8|product-service|deployment|product-service|product-service
ai-service-L8|ai-service|deployment|ai-service|ai-service
virtual-customer-L8|virtual-customer|deployment|virtual-customer|virtual-customer
virtual-worker-L8|virtual-worker|deployment|virtual-worker|virtual-worker
bestbuy-analytics-exporter|analytics-exporter|cronjob|analytics-exporter|analytics-exporter
"

case "${1:-help}" in
  docker)
    TOKEN_FILE="$SECRETS_DIR/docker-token.txt"
    [ -s "$TOKEN_FILE" ] || { echo "ERROR: put your new Docker Hub token in $TOKEN_FILE"; exit 1; }
    for line in $COMPONENTS; do
      IFS='|' read -r repo image kind name container <<< "$line"
      r="$GITHUB_USER/$repo"; echo "===== $r"
      gh secret set DOCKER_USERNAME --repo "$r" --body "$DOCKER_USER"
      tr -d '\r\n' < "$TOKEN_FILE" | gh secret set DOCKER_PASSWORD --repo "$r"
      gh variable set DOCKER_IMAGE_NAME --repo "$r" --body "$image"
      gh variable set K8S_KIND          --repo "$r" --body "$kind"
      gh variable set DEPLOYMENT_NAME   --repo "$r" --body "$name"
      gh variable set CONTAINER_NAME    --repo "$r" --body "$container"
      # The old Lab 9 cluster is deleted: remove its kubeconfig so the deploy step is skipped (not failed)
      gh secret delete KUBE_CONFIG_DATA --repo "$r" 2>/dev/null && echo "  removed old KUBE_CONFIG_DATA" || true
    done
    ;;
  kube)
    [ -s "$KUBECONFIG_FILE" ] || { echo "ERROR: $KUBECONFIG_FILE missing. Run: bash scripts/azure-setup.sh aks"; exit 1; }
    for line in $COMPONENTS; do
      repo="${line%%|*}"
      base64 -w0 "$KUBECONFIG_FILE" | gh secret set KUBE_CONFIG_DATA --repo "$GITHUB_USER/$repo"
    done
    ;;
  run)
    for line in $COMPONENTS; do
      repo="${line%%|*}"
      gh workflow run ci_cd.yaml --repo "$GITHUB_USER/$repo" --ref main && echo "started $repo"
    done
    ;;
  status)
    for line in $COMPONENTS; do
      repo="${line%%|*}"
      echo "== $repo"
      gh run list --repo "$GITHUB_USER/$repo" --workflow ci_cd.yaml --limit 1 \
        --json status,conclusion,displayTitle,url --template '{{range .}}{{.status}} {{.conclusion}}  {{.url}}{{"\n"}}{{end}}'
    done
    ;;
  *) sed -n '4,12p' "$0";;
esac
