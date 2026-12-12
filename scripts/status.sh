#!/usr/bin/env bash
# AI DISCLOSURE: Written with help from Claude (Anthropic, 2026). Reviewed by Georges Ndongmo Ngepi.
# One screen that shows the state of the whole system (good for screenshots and the video).
# Usage: bash scripts/status.sh
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/config.sh

echo "== Pods";      kubectl get pods -o wide
echo; echo "== Public URLs"
for s in store-front store-admin; do
  ip=$(kubectl get service "$s" -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null)
  echo "  $s: http://${ip:-<pending>}"
done
echo; echo "== Service Bus queue '$SB_QUEUE' (messages waiting = orders not yet picked up by makeline)"
az servicebus queue show --namespace-name "$SB_NAMESPACE" -g "$RG" --name "$SB_QUEUE" \
  --query "{active:countDetails.activeMessageCount, deadLetter:countDetails.deadLetterMessageCount}" -o table
echo; echo "== CronJob";  kubectl get cronjob analytics-exporter 2>/dev/null
echo; echo "== AKS power state: $(az aks show -n "$AKS_NAME" -g "$RG" --query powerState.code -o tsv 2>/dev/null)"
