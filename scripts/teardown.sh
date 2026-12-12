#!/usr/bin/env bash
# AI DISCLOSURE: Written with help from Claude (Anthropic, 2026). Reviewed by Georges Ndongmo Ngepi.
# Deletes EVERYTHING in Azure for this project (one resource group = one command).
# Run it only when the video is uploaded and the README is final.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/config.sh
read -r -p "Type DELETE to remove resource group $RG and everything in it: " answer
[ "$answer" = "DELETE" ] || { echo "Cancelled."; exit 0; }
az group delete --name "$RG" --yes --no-wait
echo "Deletion started. Check in 10 minutes with:  az group list -o table"
echo "Also do by hand:"
echo "  1. Azure Data Explorer free cluster: https://dataexplorer.azure.com/freecluster -> delete (optional, it is free)"
echo "  2. Docker Hub -> Account settings -> Personal access tokens -> delete the token 'github-actions-bestbuy'"
echo "  3. Delete the folder $SECRETS_DIR when you no longer need it"
