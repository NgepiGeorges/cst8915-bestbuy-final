#!/usr/bin/env bash
# AI DISCLOSURE: Written with help from Claude (Anthropic, 2026). Reviewed by Georges Ndongmo Ngepi.
# Stop the AKS cluster between work sessions to stop paying for the VM.
# Usage: bash scripts/aks.sh stop | start | state
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/config.sh
case "${1:-state}" in
  stop)  az aks stop  -n "$AKS_NAME" -g "$RG"; echo "Stopped. VM cost stopped (small disk + IP cost continues).";;
  start) az aks start -n "$AKS_NAME" -g "$RG"; kubectl get nodes; echo "Started. Public IPs stay the same.";;
  *)     az aks show -n "$AKS_NAME" -g "$RG" --query "{name:name, power:powerState.code, nodes:agentPoolProfiles[0].count}" -o table;;
esac
