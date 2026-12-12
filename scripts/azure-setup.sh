#!/usr/bin/env bash
# AI DISCLOSURE: Written with help from Claude (Anthropic, 2026). Reviewed by Georges Ndongmo Ngepi.
# Creates the Azure resources for the Best Buy prototype, ONE STEP AT A TIME.
#
# Usage (from the repository folder, in Git Bash):
#   bash scripts/azure-setup.sh check        # region + quota + providers check (free)
#   bash scripts/azure-setup.sh rg           # resource group
#   bash scripts/azure-setup.sh cosmos       # Cosmos DB for MongoDB (serverless) + database + collection
#   bash scripts/azure-setup.sh servicebus   # Service Bus (Basic) + queue + 2 SAS policies
#   bash scripts/azure-setup.sh storage      # Storage account + container
#   bash scripts/azure-setup.sh aks          # AKS cluster (1 node)  <-- this one costs money per hour
#   bash scripts/azure-setup.sh secrets      # writes keys to ~/bestbuy-secrets/bestbuy.env (never printed)
#   bash scripts/azure-setup.sh list         # shows everything in the resource group
#
# Nothing secret is ever printed on the screen by this script.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/config.sh

step="${1:-help}"

case "$step" in
  check)
    echo "== Subscription"; az account show --query "{name:name, id:id}" -o table
    echo "== Is $NODE_SIZE allowed in $LOCATION? (empty [] = YES)"
    az vm list-skus -l "$LOCATION" --size "$NODE_SIZE" --query "[0].restrictions" -o json
    echo "== vCPU quota for the DSv6 family in $LOCATION (need 2 free)"
    az vm list-usage -l "$LOCATION" --query "[?contains(name.value,'DSv6')].{name:name.localizedValue, used:currentValue, limit:limit}" -o table
    echo "== Registering resource providers (safe to repeat)"
    for p in Microsoft.ContainerService Microsoft.DocumentDB Microsoft.ServiceBus Microsoft.Storage; do
      az provider register --namespace "$p" --output none
      echo "  $p: $(az provider show --namespace "$p" --query registrationState -o tsv)"
    done
    echo "== Name check"
    echo "  Service Bus name free?  $(az servicebus namespace exists --name "$SB_NAMESPACE" --query nameAvailable -o tsv)"
    echo "  Storage name free?      $(az storage account check-name --name "$STORAGE_ACCOUNT" --query nameAvailable -o tsv)"
    echo "  Cosmos name taken?      $(az cosmosdb check-name-exists --name "$COSMOS_ACCOUNT")"
    ;;

  rg)
    az group create --name "$RG" --location "$LOCATION" --tags $TAGS -o table
    ;;

  cosmos)
    echo "Creating Cosmos DB account (serverless, MongoDB API 6.0). This takes 5-10 minutes..."
    az cosmosdb create \
      --name "$COSMOS_ACCOUNT" --resource-group "$RG" \
      --kind MongoDB --server-version 6.0 \
      --capabilities EnableServerless EnableMongo \
      --default-consistency-level Session \
      --locations regionName="$LOCATION" failoverPriority=0 isZoneRedundant=False \
      --tags $TAGS \
      --query "{name:name, location:location, kind:kind}" -o table
    az cosmosdb mongodb database create --account-name "$COSMOS_ACCOUNT" --resource-group "$RG" \
      --name "$COSMOS_DB" --query name -o tsv
    # Shard (partition) key = orderid: many different values, and makeline always reads/updates by orderid.
    az cosmosdb mongodb collection create --account-name "$COSMOS_ACCOUNT" --resource-group "$RG" \
      --database-name "$COSMOS_DB" --name "$COSMOS_COLLECTION" \
      --shard "orderid" --idx @scripts/cosmos-indexes.json --query name -o tsv
    echo "Cosmos DB ready: account=$COSMOS_ACCOUNT database=$COSMOS_DB collection=$COSMOS_COLLECTION"
    ;;

  servicebus)
    az servicebus namespace create --name "$SB_NAMESPACE" --resource-group "$RG" \
      --location "$LOCATION" --sku Basic --tags $TAGS --query "{name:name, sku:sku.name}" -o table
    az servicebus queue create --namespace-name "$SB_NAMESPACE" --resource-group "$RG" \
      --name "$SB_QUEUE" --query name -o tsv
    # Least privilege: order-service can only SEND, makeline-service can only LISTEN (receive).
    az servicebus queue authorization-rule create --namespace-name "$SB_NAMESPACE" --resource-group "$RG" \
      --queue-name "$SB_QUEUE" --name order-sender --rights Send --query name -o tsv
    az servicebus queue authorization-rule create --namespace-name "$SB_NAMESPACE" --resource-group "$RG" \
      --queue-name "$SB_QUEUE" --name makeline-listener --rights Listen --query name -o tsv
    echo "Service Bus ready: $SB_NAMESPACE / queue $SB_QUEUE"
    ;;

  storage)
    az storage account create --name "$STORAGE_ACCOUNT" --resource-group "$RG" --location "$LOCATION" \
      --sku Standard_LRS --kind StorageV2 --access-tier Hot \
      --min-tls-version TLS1_2 --allow-blob-public-access false --tags $TAGS \
      --query "{name:name, sku:sku.name}" -o table
    az storage container create --name "$STORAGE_CONTAINER" --account-name "$STORAGE_ACCOUNT" \
      --auth-mode key --account-key "$(az storage account keys list -n "$STORAGE_ACCOUNT" -g "$RG" --query [0].value -o tsv)" \
      --query created -o tsv
    echo "Storage ready: $STORAGE_ACCOUNT / container $STORAGE_CONTAINER"
    ;;

  aks)
    echo "Creating AKS (1 node $NODE_SIZE, Free tier). This takes 5-10 minutes. Cost starts NOW."
    az aks create --name "$AKS_NAME" --resource-group "$RG" --location "$LOCATION" \
      --tier free --node-count 1 --node-vm-size "$NODE_SIZE" \
      --node-osdisk-type Managed --node-osdisk-size 30 \
      --generate-ssh-keys --tags $TAGS \
      --query "{name:name, state:provisioningState, k8s:kubernetesVersion}" -o table
    mkdir -p "$SECRETS_DIR"
    az aks get-credentials --name "$AKS_NAME" --resource-group "$RG" --overwrite-existing
    az aks get-credentials --name "$AKS_NAME" --resource-group "$RG" --file "$KUBECONFIG_FILE" --overwrite-existing
    kubectl get nodes
    ;;

  secrets)
    mkdir -p "$SECRETS_DIR"
    SENDER_KEY=$(az servicebus queue authorization-rule keys list --namespace-name "$SB_NAMESPACE" -g "$RG" \
      --queue-name "$SB_QUEUE" --name order-sender --query primaryKey -o tsv | tr -d '\r')
    LISTENER_KEY=$(az servicebus queue authorization-rule keys list --namespace-name "$SB_NAMESPACE" -g "$RG" \
      --queue-name "$SB_QUEUE" --name makeline-listener --query primaryKey -o tsv | tr -d '\r')
    DB_URI=$(az cosmosdb keys list --name "$COSMOS_ACCOUNT" -g "$RG" --type connection-strings \
      --query "connectionStrings[0].connectionString" -o tsv | tr -d '\r')
    ST_CONN=$(az storage account show-connection-string --name "$STORAGE_ACCOUNT" -g "$RG" \
      --query connectionString -o tsv | tr -d '\r')
    {
      echo "ORDER_QUEUE_SENDER_KEY=$SENDER_KEY"
      echo "ORDER_QUEUE_LISTENER_KEY=$LISTENER_KEY"
      echo "ORDER_DB_URI=$DB_URI"
      echo "STORAGE_CONNECTION_STRING=$ST_CONN"
    } > "$SECRETS_ENV"
    chmod 600 "$SECRETS_ENV"
    echo "Wrote 4 secrets to $SECRETS_ENV (values are NOT shown). Lines in file: $(wc -l < "$SECRETS_ENV")"
    echo "Check: every value is filled (should print 4):"
    grep -c '=.\+' "$SECRETS_ENV"
    ;;

  list)
    az resource list --resource-group "$RG" --query "[].{name:name, type:type, location:location}" -o table
    ;;

  *)
    sed -n '4,16p' "$0"
    ;;
esac
