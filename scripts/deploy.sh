#!/usr/bin/env bash
# AI DISCLOSURE: Written with help from Claude (Anthropic, 2026). Reviewed by Georges Ndongmo Ngepi.
# Deploys the Best Buy prototype to AKS.
#   - creates/updates the Secret "bestbuy-secrets" from ~/bestbuy-secrets/bestbuy.env (not in Git)
#   - applies the ConfigMap and all manifests in "Deployment Files/"
# Usage:  bash scripts/deploy.sh
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/config.sh

if [ ! -s "$SECRETS_ENV" ]; then
  echo "ERROR: $SECRETS_ENV not found. Run: bash scripts/azure-setup.sh secrets"; exit 1
fi
sed -i 's/\r$//' "$SECRETS_ENV"   # remove Windows line endings if the file was opened in Notepad

echo "== Kubernetes context: $(kubectl config current-context)"

echo "== 1. Secret bestbuy-secrets (values are not shown)"
( cd "$SECRETS_DIR" && kubectl create secret generic bestbuy-secrets \
    --from-env-file=bestbuy.env --dry-run=client -o yaml ) | kubectl apply -f -

if [ -f "$SECRETS_DIR/openai-secrets.yaml" ]; then
  echo "== 1b. OpenAI secrets found -> deploying ai-service"
  ( cd "$SECRETS_DIR" && cat openai-secrets.yaml ) | kubectl apply -f -
  kubectl apply -f "Deployment Files/ai-service.yaml"
else
  echo "== 1b. No $SECRETS_DIR/openai-secrets.yaml -> ai-service skipped (optional component)"
fi

echo "== 2. ConfigMap"
kubectl apply -f "Deployment Files/config-maps.yaml"

echo "== 3. Application"
kubectl apply -f "Deployment Files/bestbuy-all-in-one.yaml"

echo "== 4. Analytics exporter (CronJob)"
kubectl apply -f "Deployment Files/analytics-exporter-cronjob.yaml"

echo "== 5. Waiting for the main Deployments (max 5 min each)"
for d in order-service makeline-service product-service store-front store-admin; do
  kubectl rollout status deployment/"$d" --timeout=300s
done

echo "== 6. Public IPs (EXTERNAL-IP can say <pending> for 1-2 minutes)"
kubectl get service store-front store-admin
echo
echo "Data generators are NOT started yet. Start them when you are ready:"
echo "  kubectl apply -f \"Deployment Files/admin-tasks.yaml\""
