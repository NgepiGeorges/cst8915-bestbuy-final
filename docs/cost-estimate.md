<!-- AI DISCLOSURE: Draft written with help from Claude (Anthropic, 2026). Numbers must be checked by Georges in the Azure Pricing Calculator (currency CAD) before submission. -->
# Monthly cost estimate - Best Buy Cloud Store (10,000 orders / month)

> **Update 2026-12-12 (after the Azure Pricing Calculator check):** AKS nodes confirmed at 163.52 USD. Azure Data Explorer Dev/Test is **156.22 USD** (engine 105.12 + data management 51.10), not 91.98: my first draft forgot the data management instance. **Corrected total: 424.14 USD ≈ 585 CAD / month.** The README section 6 table is the final version. Calculator export: [pricing-calculator-2026-12-12.pdf](pricing-calculator-2026-12-12.pdf).

**Status:** DRAFT from public list prices in USD, converted at **1 USD = 1.38 CAD**.
Before you submit, open the [Azure Pricing Calculator](https://azure.microsoft.com/pricing/calculator/),
set **Currency = Canadian Dollar (CA$)** and **Region = Canada Central**, add each line below, and replace the CAD column
with the calculator numbers. Then change *Status* to "Verified in Azure Pricing Calculator on <date>" and save a
screenshot as `evidence/cost-calculator.png`.

## Assumptions
- **Region for the estimate: Canada Central** (Best Buy Canada customers, Canadian data residency).
  The prototype itself runs in **Sweden Central** because my student subscription blocks the VM sizes I need in Canada Central (see Trade-offs in the README).
- **Workload:** 10,000 orders per month (~14 per hour on average), about 2 products per order, ~1 KB per order document.
- **Hours:** 730 hours per month, services run 24/7.
- **Prices:** pay-as-you-go list prices **before any student credit or discount**, Linux, no reserved instances.
- **Production sizing:** 2 nodes (one node can fail), AKS Standard tier (uptime SLA).
- Analytics export runs **once per day** in production (hourly in the prototype).
- Not included: Azure Monitor / Log Analytics, Defender, backup beyond the free Cosmos DB periodic backup, support plan, taxes.

## Estimate per service
| # | Service | Tier / size | Usage assumption | USD / month | CAD / month |
|---|---------|-------------|------------------|------------:|------------:|
| 1 | Azure Kubernetes Service - control plane | Standard tier (uptime SLA) | 730 h x $0.10/h | 73.00 | 100.74 |
| 2 | AKS worker nodes | 2 x Standard_D2s_v6 Linux (2 vCPU, 8 GB), pay-as-you-go | 2 nodes x 730 h x $0.112/h | 163.52 | 225.66 |
| 3 | Node OS disks | 2 x 32 GB Standard SSD (E4) | 2 x ~$2.40/month | 4.80 | 6.62 |
| 4 | Load Balancer | Standard, up to 5 rules | 730 h x $0.025/h (data processed ~0) | 18.25 | 25.18 |
| 5 | Public IP addresses | 2 x Standard static IPv4 (store-front, store-admin) | 2 x 730 h x $0.005/h | 7.30 | 10.07 |
| 6 | Azure Service Bus | Basic tier, 1 queue | ~0.12 M operations (10,000 orders x 3 ops + worker polling) x $0.05 per M | 0.05 | 0.07 |
| 7 | Azure Cosmos DB for MongoDB | Serverless, 1 region | ~1 M RU (writes, status updates, reads, daily export) x $0.25 per M + <1 GB x $0.25 | 0.50 | 0.69 |
| 8 | Azure Blob Storage | Standard LRS, Hot | <1 GB of CSV + a few thousand operations | 0.50 | 0.69 |
| 9 | Azure Data Explorer | Dev/Test cluster, 1 x E2a v4 (no SLA, no ADX markup), 24/7 | 730 h x ~$0.126/h | 91.98 | 126.93 |
| 10 | Bandwidth (egress) | Internet egress | < 100 GB/month (first 100 GB free) | 0.00 | 0.00 |
| | **Total** | | | **359.90** | **496.66** |

### What drives the cost
- About **66 %** of the total is **AKS** (nodes + control plane). The two "pay per use" services that carry the
  business data, **Service Bus** and **Cosmos DB serverless**, cost **less than 1 CAD** at this volume.
- **Azure Data Explorer** is the second-biggest line. A Dev/Test cluster can be **stopped** outside business hours:
  8 h x 22 working days = 176 h -> about **22.18 USD (30.60 CAD)** instead of 91.98 USD.

### Cheaper option (if the manager accepts no SLA)
AKS Free tier + 1 node + ADX stopped outside business hours: about **135.34 USD (186.76 CAD) / month**.
Risk: no uptime SLA, and one node is a single point of failure.

## What the prototype really cost me (Sweden Central)
Fill this from Cost Management -> Cost analysis (group by service), resource group `bestbuy-final-rg`:

| Service | Real cost (CAD) |
|---------|---------------:|
| Virtual Machines (AKS node) | |
| Load Balancer + Public IP | |
| Storage (disks + blob) | |
| Service Bus | |
| Azure Cosmos DB | |
| **Total** | |

## Pricing sources
- Microsoft. (n.d.). *Azure pricing calculator*. https://azure.microsoft.com/pricing/calculator/
- Microsoft. (n.d.). *Azure Kubernetes Service (AKS) pricing*. https://azure.microsoft.com/pricing/details/kubernetes-service/
- Microsoft. (n.d.). *Linux virtual machines pricing*. https://azure.microsoft.com/pricing/details/virtual-machines/linux/
- Microsoft. (n.d.). *Managed disks pricing*. https://azure.microsoft.com/pricing/details/managed-disks/
- Microsoft. (n.d.). *Load Balancer pricing*. https://azure.microsoft.com/pricing/details/load-balancer/
- Microsoft. (n.d.). *IP addresses pricing*. https://azure.microsoft.com/pricing/details/ip-addresses/
- Microsoft. (n.d.). *Service Bus pricing*. https://azure.microsoft.com/pricing/details/service-bus/
- Microsoft. (n.d.). *Azure Cosmos DB serverless pricing*. https://azure.microsoft.com/pricing/details/cosmos-db/serverless/
- Microsoft. (n.d.). *Azure Blob Storage pricing*. https://azure.microsoft.com/pricing/details/storage/blobs/
- Microsoft. (n.d.). *Azure Data Explorer pricing*. https://azure.microsoft.com/pricing/details/data-explorer/
- Microsoft. (2026). *Azure Data Explorer pricing calculator*. Microsoft Learn. https://learn.microsoft.com/azure/data-explorer/pricing-calculator
- Microsoft. (n.d.). *Bandwidth pricing*. https://azure.microsoft.com/pricing/details/bandwidth/
