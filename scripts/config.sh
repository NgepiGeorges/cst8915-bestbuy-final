#!/usr/bin/env bash
# AI DISCLOSURE: Written with help from Claude (Anthropic, 2026). Reviewed by Georges Ndongmo Ngepi.
# Shared names for all scripts. ONE region and ONE resource group for every Azure resource.
# If a name is already taken in Azure (global names), change SUFFIX and also the 2 host names
# in "Deployment Files/config-maps.yaml".

SUFFIX="ngepi26"
LOCATION="swedencentral"                 # same region for everything
RG="bestbuy-final-rg"                    # one resource group for everything

AKS_NAME="bestbuy-aks"
NODE_SIZE="Standard_D2s_v6"              # proven to work on this subscription in Sweden Central
SB_NAMESPACE="bestbuy-sb-${SUFFIX}"      # Service Bus namespace (global name)
SB_QUEUE="orders"
COSMOS_ACCOUNT="bestbuy-cosmos-${SUFFIX}"  # Cosmos DB account (global name, lowercase)
COSMOS_DB="orderdb"
COSMOS_COLLECTION="orders"
STORAGE_ACCOUNT="bbanalytics${SUFFIX}"   # 3-24 lowercase letters/numbers, global name
STORAGE_CONTAINER="analytics"

GITHUB_USER="NgepiGeorges"
DOCKER_USER="ngepigeorges"

# Secrets live OUTSIDE the Git repository, in your Windows user folder.
SECRETS_DIR="$HOME/bestbuy-secrets"
SECRETS_ENV="$SECRETS_DIR/bestbuy.env"
KUBECONFIG_FILE="$SECRETS_DIR/kubeconfig"

TAGS="project=cst8915-final owner=georges"
