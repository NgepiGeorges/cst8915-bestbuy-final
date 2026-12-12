# Evidence (screenshots)

Put the screenshots from the step-by-step guide here. Check each one for secrets BEFORE you commit it
(no keys, no connection strings, no SAS URLs, no tokens).

| File | Shows |
|------|-------|
| 01-region-check.png | `azure-setup.sh check` output |
| 02-resource-group.png | Portal: all resources in `bestbuy-final-rg`, one region |
| 03-cosmos-collection.png | Cosmos DB Data Explorer: `orderdb` / `orders`, shard key `orderid` |
| 04-servicebus-queue.png | Service Bus queue `orders` + SAS policies (names only) |
| 05-storage-container.png | Storage container `analytics` |
| 06-aks-nodes.png | `kubectl get nodes` |
| 07-actions-runs.png | GitHub Actions: green runs |
| 08-dockerhub-tags.png | Docker Hub: `:bestbuy` and `:<sha>` tags |
| 09-pods-running.png | `bash scripts/status.sh` |
| 10-store-front.png | Best Buy store with products |
| 11-order-in-queue.png | Queue active message count = 1 |
| 12-order-in-cosmos.png | The order document in Cosmos DB (status 0) |
| 13-order-complete.png | store-admin after Complete + status 2 in Cosmos |
| 14-exporter-log.png | Exporter log with `"match": true` |
| 15-blob-csv.png | CSV files in Blob Storage |
| 16-adx-revenue.png | ADX revenue-by-category chart |
| 17-adx-backlog.png | ADX share of orders waiting |
| 18-adx-proof.png | ADX proof totals |
| 19-mongo-proof.png | Mongo shell proof totals (same numbers) |
| 20-adx-quality.png | Data quality checks = 0 |
| 21-cost-calculator.png | Azure Pricing Calculator estimate (CAD) |
| 22-cost-analysis.png | Cost Management: real cost of the prototype |
