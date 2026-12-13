**CST8915 Full-stack Cloud-native Development – Final Project**

**Student:** Georges Ndongmo Ngepi

**Student ID :** 041131489

**Professor:** Ramy Mohamed

Algonquin College · Fall 2026

**Video** : https://www.youtube.com/watch?v=m1Bd-10Gnio 
>
> This is a **student prototype**. It is not affiliated with Best Buy. The logo and product pictures are my own simple drawings.

---

## 1. What this prototype does

| Who | What they can do | Where |
|-----|------------------|-------|
| **Customer** | Browses 10 electronics products and places an order | `store-front` (public IP) |
| **Employee** | Sees orders that wait, and completes them | `store-admin` (public IP) |
| **Store manager** | Gets an answer to a business question, with proof that it is correct | Azure Data Explorer (KQL) |

**Manager question:** *"Which product categories bring the most revenue, and what share of orders is still waiting to be fulfilled?"*

---

## 2. Architecture

![Architecture diagram](docs/architecture.svg)

**How one order moves through the system**

1. The customer clicks **Checkout** in `store-front`.
2. `store-front` sends the order to `order-service` (inside the cluster).
3. `order-service` **sends** the order as a message to **Azure Service Bus** (queue `orders`, AMQP over TLS, port 5671). It returns to the customer at once – the work continues asynchronously.
4. `makeline-service` **receives** the message from the queue.
5. `makeline-service` **saves** the order in **Azure Cosmos DB for MongoDB** with status `0 = Pending` and the time `createdat`.
6. An employee (or `virtual-worker`) clicks **Complete** in `store-admin` → status becomes `2 = Complete` in Cosmos DB.
7. Every hour, the `analytics-exporter` CronJob **reads all orders** from Cosmos DB…
8. …writes a CSV file (one row per order line) and a proof summary to **Azure Blob Storage**…
9. …and the CSV is ingested into **Azure Data Explorer**,
10. where KQL queries answer the manager question.

**Deployment:** every component has its own GitHub repository and its own **GitHub Actions** pipeline:
`test → build and push image to Docker Hub (:<commit-sha> and :bestbuy) → kubectl set image in AKS`.

---

## 3. Components, images and pipelines

| # | Component | Language | Source code | Docker Hub image | Successful pipeline run |
|---|-----------|----------|-------------|------------------|-------------------------|
| 1 | store-front | Vue.js | [NgepiGeorges/store-front-L8](https://github.com/NgepiGeorges/store-front-L8) | [ngepigeorges/store-front](https://hub.docker.com/r/ngepigeorges/store-front) | [✅ run #49044815915](https://github.com/NgepiGeorges/store-front-L8/actions/runs/49044815915) |
| 2 | store-admin | Vue.js | [NgepiGeorges/store-admin-L8](https://github.com/NgepiGeorges/store-admin-L8) | [ngepigeorges/store-admin](https://hub.docker.com/r/ngepigeorges/store-admin) | [✅ run #49044818656](https://github.com/NgepiGeorges/store-admin-L8/actions/runs/49044818656) |
| 3 | order-service | Node.js | [NgepiGeorges/order-service-L8](https://github.com/NgepiGeorges/order-service-L8) | [ngepigeorges/order-service](https://hub.docker.com/r/ngepigeorges/order-service) | [✅ run #49044821022](https://github.com/NgepiGeorges/order-service-L8/actions/runs/49044821022) |
| 4 | makeline-service | Go | [NgepiGeorges/makeline-service-L8](https://github.com/NgepiGeorges/makeline-service-L8) | [ngepigeorges/makeline-service](https://hub.docker.com/r/ngepigeorges/makeline-service) | [✅ run #49044823025](https://github.com/NgepiGeorges/makeline-service-L8/actions/runs/49044823025) |
| 5 | product-service | Rust | [NgepiGeorges/product-service-L8](https://github.com/NgepiGeorges/product-service-L8) | [ngepigeorges/product-service](https://hub.docker.com/r/ngepigeorges/product-service) | [✅ run #49044825619](https://github.com/NgepiGeorges/product-service-L8/actions/runs/49044825619) |
| 6 | ai-service (optional, image built; not deployed – no OpenAI key) | Python | [NgepiGeorges/ai-service-L8](https://github.com/NgepiGeorges/ai-service-L8) | [ngepigeorges/ai-service](https://hub.docker.com/r/ngepigeorges/ai-service) | [✅ run #49044829042](https://github.com/NgepiGeorges/ai-service-L8/actions/runs/49044829042) |
| 7 | virtual-customer | Rust | [NgepiGeorges/virtual-customer-L8](https://github.com/NgepiGeorges/virtual-customer-L8) | [ngepigeorges/virtual-customer](https://hub.docker.com/r/ngepigeorges/virtual-customer) | [✅ run #49044832213](https://github.com/NgepiGeorges/virtual-customer-L8/actions/runs/49044832213) |
| 8 | virtual-worker | Rust | [NgepiGeorges/virtual-worker-L8](https://github.com/NgepiGeorges/virtual-worker-L8) | [ngepigeorges/virtual-worker](https://hub.docker.com/r/ngepigeorges/virtual-worker) | [✅ run #49044834986](https://github.com/NgepiGeorges/virtual-worker-L8/actions/runs/49044834986) |
| 9 | analytics-exporter (new) | Python | [NgepiGeorges/bestbuy-analytics-exporter](https://github.com/NgepiGeorges/bestbuy-analytics-exporter) | [ngepigeorges/analytics-exporter](https://hub.docker.com/r/ngepigeorges/analytics-exporter) | [✅ run #49044837765](https://github.com/NgepiGeorges/bestbuy-analytics-exporter/actions/runs/49044837765) |

Every pipeline is the same file (`.github/workflows/ci_cd.yaml`). Each repository only has different **variables**
(`DOCKER_IMAGE_NAME`, `K8S_KIND`, `DEPLOYMENT_NAME`, `CONTAINER_NAME`) and **secrets**
(`DOCKER_USERNAME`, `DOCKER_PASSWORD`, `KUBE_CONFIG_DATA`). Images are tagged with the **commit SHA**, so I always know which code is running.

**Unit tests in the pipeline**

| Component | What the test job checks |
|-----------|--------------------------|
| makeline-service | `go test` – an order from the queue gets a 9-digit ID, status Pending and a valid `createdAt` time |
| product-service | `cargo test` – exactly 10 products, IDs 1–10, every product has a price and a local image |
| virtual-customer | `cargo test` – orders use only catalog IDs and catalog prices, quantity 1–2, no duplicate product |
| analytics-exporter | `pytest` (7 tests) – CSV rows, totals, unknown products kept, database aggregation equals CSV summary |
| store-front, store-admin | the Vue app builds without errors (`npm ci && npm run build`) |
| order-service, ai-service | dependencies install and the code has no syntax error (the starter code has no unit tests) |
| virtual-worker | no tests in the starter code (the pipeline says so in a notice) |

---

## 4. Azure services and why I chose them

| Need | Azure service | Tier | Why this choice |
|------|---------------|------|-----------------|
| Run the containers | **Azure Kubernetes Service** | Free tier, 1 node `Standard_D2s_v6` | Course platform; Deployments restart failed pods; ConfigMaps and Secrets keep configuration out of the images (Twelve-Factor, Week 14). |
| Message broker | **Azure Service Bus** | **Basic**, queue `orders` | A **managed** backing service replaces the RabbitMQ pod from Lab 7/8 – no lost messages when a pod restarts, no broker to patch (Week 10). The starter code already speaks AMQP 1.0, so only configuration changed. Basic has queues, which is all this flow needs, and costs per operation. |
| Order database | **Azure Cosmos DB for MongoDB (RU)** | **Serverless**, MongoDB API **7.0** (`bestbuy-cosmos6-ngepi26`) | Managed, MongoDB-compatible (the Go code did not change for the database). Serverless = pay only for request units used; perfect for a small, bursty prototype. Shard key `orderid` (many different values, every read/update uses it). |
| Analytics storage | **Azure Blob Storage** | Standard LRS, Hot | Cheap place for the exported CSV files and proof summaries; keeps history (one file per export). |
| Analytics engine | **Azure Data Explorer** | **Free cluster** `bestbuy-free`, Europe (North Europe), database `bestbuy` | Managed analytics service with KQL, fast aggregations and built-in charts for the manager. The free cluster costs $0 and does not need my subscription. |
| Images | **Docker Hub** | Free | Used in all labs; GitHub Actions already logs in to it. |

### Security choices
- **No key or connection string is in Git.** Secrets are in `~/bestbuy-secrets/` on my PC, in the Kubernetes Secret `bestbuy-secrets`, and in GitHub Actions secrets.
- **Least privilege on Service Bus:** `order-service` uses the SAS policy `order-sender` (**Send** only); `makeline-service` uses `makeline-listener` (**Listen** only).
- Storage account: public blob access **disabled**, TLS 1.2 minimum.

### Trade-offs I considered
1. **Managed vs owned broker/database.** Managed Service Bus + Cosmos DB cost a little money and give less control than RabbitMQ/MongoDB pods, but they remove the data-loss problem I reproduced in Lab 7 and the operations work. For a retailer, losing an order costs more than a few cents.
2. **Cosmos DB serverless vs provisioned throughput.** Serverless has no minimum cost (about $0.25 per million RU) but has no fixed performance guarantee for big sustained traffic. At 10,000 orders/month, serverless is far cheaper. If traffic becomes constant and high, switch to autoscale provisioned throughput.
3. **Service Bus Basic vs Standard.** Basic is almost free but has no topics and no duplicate detection. Standard (~10 USD/month base) would let several services subscribe to "order placed" events. I kept Basic because the flow has one producer and one consumer.
4. **Region.** The cost estimate uses **Canada Central** (Canadian customers and data residency). The prototype runs in **Sweden Central** because my subscription blocks the `D2s_v6`/`B2s_v2` sizes in Canada Central (`NotAvailableForSubscription`). All Azure resources of my subscription are in **one region and one resource group** (`bestbuy-final-rg`) to avoid cross-region traffic and to delete everything with one command. The only exception is the **ADX free cluster**: it is managed by Microsoft outside my subscription and only lets me choose a continent, so it runs in Europe (North Europe).
5. **ADX free cluster vs paid cluster.** The free cluster has no SLA and limited size – fine for a prototype, not for production. Production would use a Dev/Test or production ADX cluster (see cost estimate).

---

## 5. Business analytics and proof

**Question:** *Which product categories bring the most revenue, and what share of orders is still waiting to be fulfilled?*

**Data:** all orders created by the running application (customers + `virtual-customer`), exported from Cosmos DB by `analytics-exporter`.
To make the result meaningful, I changed `virtual-customer` to use the **real catalog prices** and a **popularity weight** per product (the starter code used random prices from 1 to 100).

**Queries:** [`analytics/kql/`](analytics/kql/) – `03_manager_question.kql` (revenue by category) and `05_fulfilment_backlog.kql` (share of orders waiting).

### Result (export 2026-12-13 00:37 UTC – 238 orders, 467 order lines)

| Category | Revenue (CAD) | Orders | Share of revenue |
|----------|--------------:|-------:|-----------------:|
| Laptops | 136,299.08 | 59 | 28.7 % |
| TVs | 103,898.98 | 67 | 21.9 % |
| Phones | 79,999.20 | 53 | 16.8 % |
| Audio | 56,357.87 | 124 | 11.9 % |
| Gaming | 40,949.37 | 46 | 8.6 % |
| Tablets | 30,599.32 | 42 | 6.4 % |
| Wearables | 26,799.33 | 45 | 5.6 % |
| **Total** | **474,903.15** | **238** | **100 %** |

| Fulfilment status | Orders | Share |
|-------------------|-------:|------:|
| Complete | 200 | 84 % |
| **Pending (still waiting)** | **38** | **16 %** |

**Answer to the manager:** **Laptops bring the most revenue (28.7 %)**, followed by TVs (21.9 %) and Phones (16.8 %). Audio products are in the most orders (124) but bring less revenue because their price is lower. **16 % of orders were still waiting** to be fulfilled at export time, so the store should add fulfilment staff at peak times.

*Note: the data was generated by `virtual-customer` (real catalog prices, weighted popularity) and `virtual-worker` (completes orders slower than customers order), plus my own test orders. It is test data, not real Best Buy sales.*

### How I know the result is correct
| Check | Tool | Result |
|-------|------|--------|
| 1. CSV totals = database totals, computed two different ways | exporter job log: `pythonSummaryFromCsv` vs `databaseAggregationSummary` (MongoDB aggregation inside Cosmos DB) | ✅ 238 orders · 467 lines · 685 units · 474,903.15 — `"match": true` |
| 2. ADX totals = exporter totals | `06_proof_totals.kql` and a row/unit check | ✅ 238 · 467 · 685 · 474,903.15 |
| 3. Status split in ADX = exporter | `05_fulfilment_backlog.kql` | ✅ Complete 200 · Pending 38 |
| 4. Data quality: unknown products, wrong prices, wrong line totals, bad quantities, missing timestamps, duplicate lines | `07_data_quality_checks.kql` | ✅ all 0 |
| 5. One order followed end to end (store-front → queue → Cosmos DB → completed) | order `437160846`: 1 × 55" TV + 2 × earbuds = 1059.97, `status 2`, `createdat 2026-12-13T00:06:46Z` | ✅ same values in store-admin and Cosmos DB |
| 6. Unit tests of the export logic (7 tests, including the aggregation) | GitHub Actions run of analytics-exporter | ✅ green |

**Problem found by the proof:** the first ADX import with the "Get data" wizard left the integer columns empty (Units = 0, UnknownProducts = 467). Check 4 caught it. I cleared the table (`.clear table Orders data`) and loaded the same CSV with `.ingest inline` (columns by position); after that all checks were correct.

Before the export I paused the data generators (`kubectl scale deployment virtual-customer virtual-worker --replicas=0`) so the data did not change between the checks.

---

## 6. Monthly cost estimate (10,000 orders/month, Canada Central)

Assumptions, all lines and sources: **[docs/cost-estimate.md](docs/cost-estimate.md)**. Pay-as-you-go list prices **before student credits**, Linux, 730 hours/month, converted at **1 USD = 1.38 CAD**.
The two biggest lines were **verified in the Azure Pricing Calculator on December 12, 2026** ([export PDF](docs/pricing-calculator-2026-12-12.pdf)): AKS nodes and Azure Data Explorer. The smaller lines come from the public pricing pages.

| Service | Tier / size | USD / month | CAD / month | Source |
|---------|-------------|------------:|------------:|--------|
| AKS control plane | Standard tier (uptime SLA), 730 h × $0.10 | 73.00 | 100.74 | AKS pricing page |
| AKS nodes | 2 × D2s v6, Linux, pay-as-you-go | 163.52 | 225.66 | ✅ Pricing Calculator |
| Node OS disks | 2 × 32 GB Standard SSD | 4.80 | 6.62 | Managed disks pricing |
| Load Balancer + 2 public IPs | Standard | 25.55 | 35.26 | LB + IP pricing |
| Azure Service Bus | Basic, ~0.12 M operations | 0.05 | 0.07 | Service Bus pricing |
| Azure Cosmos DB for MongoDB | Serverless, ~1 M RU + < 1 GB | 0.50 | 0.69 | Cosmos DB serverless pricing |
| Azure Blob Storage | Standard LRS Hot, < 1 GB | 0.50 | 0.69 | Blob pricing |
| Azure Data Explorer | Dev/Test: 1 × E2ads v5 engine (105.12) + data management (51.10) | 156.22 | 215.58 | ✅ Pricing Calculator |
| **Total** | | **424.14** | **≈ 585** | |

**What drives the cost:** compute. AKS (control plane + nodes) and the ADX cluster are about **92 %** of the total. The order data services (Service Bus + Cosmos DB) cost **under 1 CAD** at this volume.
**My first draft was too low for ADX** (I counted only the engine). The calculator showed that a Dev/Test cluster also needs a data management instance. The calculator also adds 29.71 USD of ADX storage for its default of 100 GB/day; our data is under 1 GB, so I did not include it.
**Cheaper option:** AKS Free tier + 1 node + stop the ADX cluster outside business hours (8 h × 22 days) → about **150 USD ≈ 210 CAD/month**, but with no uptime SLA and a single point of failure.

## 7. Deployment instructions

Requirements: Git Bash, Azure CLI, kubectl, GitHub CLI (`gh`), a Docker Hub account.

```bash
git clone https://github.com/NgepiGeorges/cst8915-bestbuy-final.git
cd cst8915-bestbuy-final
az login

bash scripts/azure-setup.sh check        # region, quota, providers, names
bash scripts/azure-setup.sh rg
bash scripts/azure-setup.sh cosmos       # if the CLI ignores the server version, create the account in the portal (MongoDB RU, Serverless, version 7.0) - see Troubleshooting 6
bash scripts/azure-setup.sh servicebus
bash scripts/azure-setup.sh storage
bash scripts/azure-setup.sh aks          # cost starts here
bash scripts/azure-setup.sh secrets      # keys -> ~/bestbuy-secrets/bestbuy.env (not in Git)

bash scripts/deploy.sh                   # Secret + ConfigMap + all manifests
kubectl apply -f "Deployment Files/admin-tasks.yaml"   # data generators (I used ORDERS_PER_HOUR 1200 / 600 for 20 min)
bash scripts/status.sh                   # pods, public IPs, queue length

bash scripts/github-setup.sh kube        # lets the pipelines deploy to this cluster
bash scripts/aks.sh stop                 # stop paying for the VM between sessions
bash scripts/teardown.sh                 # delete everything at the end
```

`Deployment Files/` contains: `config-maps.yaml`, `secrets.example.yaml` (shape only), `bestbuy-all-in-one.yaml`,
`ai-service.yaml` (optional), `admin-tasks.yaml`, `analytics-exporter-cronjob.yaml`.

---

## 8. Starter code reused and what I changed

Starting point: the **Algonquin Pet Store (On Steroids)** repositories by Ramy Mohamed (`ramymohamed10/*-L8`), which are based on the Microsoft AKS Store Demo. I forked all 8 repositories in Lab 8.

| Component | Reused | What I built or changed for Best Buy |
|-----------|--------|--------------------------------------|
| makeline-service | all | Added `CreatedAt` (UTC time) to every order – needed for time analytics; 9-digit order IDs instead of 5 (fewer duplicates); new unit tests `orders_test.go`. Service Bus + Cosmos DB through configuration only. |
| product-service | all | Replaced the 10 pet products with 10 electronics products (prices, descriptions, my own SVG pictures); unit tests. |
| virtual-customer | all | Orders now use catalog IDs and **real prices** with a popularity weight; 1–3 products, quantity 1–2; unit tests. |
| store-front / store-admin | all | Best Buy prototype branding (navy bar, my own logo drawing), product pictures, page titles. |
| order-service, ai-service, virtual-worker | all | No code change; new pipeline + CI checks. Service Bus through configuration (`ORDER_QUEUE_TRANSPORT=tls`, port 5671). |
| **analytics-exporter** | – | **New** Python service: Cosmos DB → CSV → Blob Storage, with a two-way proof summary, Dockerfile, 7 unit tests, CronJob. |
| Kubernetes manifests | Lab 8 | Removed MongoDB and RabbitMQ pods; added ConfigMap + Secret; new CronJob; `:bestbuy` tags. |
| CI/CD workflow | Lab 9 | One reusable workflow: test job, SHA tags, `workflow_dispatch`, works for Deployments **and** CronJobs, skips deploy if no cluster. |
| Scripts | – | New: `azure-setup.sh`, `deploy.sh`, `status.sh`, `aks.sh`, `github-setup.sh`, `teardown.sh`. |

---

## 9. Troubleshooting – challenges and what they told me

| # | Problem | What I tried | What the result told me |
|---|---------|--------------|-------------------------|
| 1 | AKS creation failed in Canada Central: `NotAvailableForSubscription` for small VM sizes | `az vm list-skus` and `az vm list-usage` per region | My subscription has region/size restrictions. Sweden Central + `Standard_D2s_v6` has quota → I used it for the prototype and kept Canada Central for the cost estimate. |
| 2 | Lab 7: orders disappeared when the RabbitMQ pod restarted | Deleted the pod and checked the queue | An owned broker without a persistent volume loses data → reason to use managed Service Bus here. |
| 3 | Lab 8: I forgot to delete a resource group for 5 days (≈ 30–40 USD) | Cost Management → cost by resource group | Now I run `az group list -o table` at the end of every session and stop AKS with `scripts/aks.sh stop`. |
| 4 | Lab 9 → final: the pipelines still had the kubeconfig of the deleted Lab 9 cluster | Read the failed `kubectl` step | The pipeline now skips the deploy step (warning) when `KUBE_CONFIG_DATA` is empty, and `github-setup.sh docker` removes the old kubeconfig. |
| 5 | Cosmos DB creation failed: `EnableServerless is not valid for Mongo accounts with ServerVersion equal to 3.2` | Read the error; added the `EnableMongo` capability in `azure-setup.sh` | The CLI was not applying `--server-version`; with `EnableMongo` the serverless account was created |
| 6 | `makeline-service` in `CrashLoopBackOff`: "server reports wire version 6, but this version of the Go driver requires at least 9 (MongoDB 4.4)" | `kubectl logs`; `az cosmosdb show` showed version 3.6; `az cosmosdb update --server-version` and `az resource update` did not change it | The database API version must match the driver. I deleted the account and created a new one in the portal with MongoDB API 7.0 (`bestbuy-cosmos6-ngepi26`); makeline started |
| 7 | ADX: Units = 0 and UnknownProducts = 467 after importing the CSV with the "Get data" wizard | `Orders \| take 3` showed empty integer columns | The wizard mapping did not fill the int columns. `.clear table` + `.ingest inline` (CSV by position) fixed it; the quality checks proved it |
| 8 | Pasting KQL into ADX failed (Bash text instead of data) | Checked what was in the clipboard | In Git Bash, selecting text with the mouse copies it and replaces the clipboard |

---

## 10. Generative AI disclosure

I used **Claude (Anthropic, model Claude Opus 5.5)** as a tutor and coding assistant for this project, following the course policy:
- **What the AI did:** helped me plan the architecture; wrote first versions of the code changes, the new `analytics-exporter`, unit tests, Kubernetes manifests, scripts, the GitHub Actions workflow, the KQL queries, the diagram, this README, the cost table draft, and my step-by-step guide and video script.
- **What I did:** ran every command, created and configured all Azure resources, deployed and tested the system, checked the analytics and the proof, fixed the problems listed above, recorded and narrated the video, and reviewed and edited all text and code. Every code file has an AI disclosure comment at the top.
- I can explain every part of the solution. My own level: I am a student; this is my first project that combines AKS, managed services, CI/CD and analytics.

Anthropic. (2026). *Claude* (Opus 5.5) [Large language model]. https://claude.ai

---

## 11. References

Microsoft. (n.d.). *Azure pricing calculator*. Retrieved December 12, 2026, from https://azure.microsoft.com/pricing/calculator/

Microsoft. (2026). *Get started with a free Azure Data Explorer cluster*. Microsoft Learn. https://learn.microsoft.com/azure/data-explorer/start-for-free

Mohamed, R. (2026a). *Week 10 – Backing services I* [Lecture slides]. CST8915 Full-stack Cloud-native Development, Algonquin College. Brightspace.

Mohamed, R. (2026b). *Week 11 – Backing services II: Algonquin Pet Store (on steroids) overview* [Lecture slides]. CST8915 Full-stack Cloud-native Development, Algonquin College. Brightspace.

Mohamed, R. (2026c). *Week 13 – Automation* [Lecture slides]. CST8915 Full-stack Cloud-native Development, Algonquin College. Brightspace.

Mohamed, R. (2026d). *Week 14 – Revision* [Lecture slides]. CST8915 Full-stack Cloud-native Development, Algonquin College. Brightspace.

Mohamed, R. (2026e). *Final project challenge — A cloud-native store for Best Buy* [Assignment]. GitHub. https://github.com/ramymohamed10/26F_Final_Project_Assignment

Mohamed, R. (2026f). *Algonquin Pet Store (on steroids) L8 repositories* [Source code]. GitHub. https://github.com/ramymohamed10

MongoDB. (2026). *Go driver: Upgrade driver versions*. https://www.mongodb.com/docs/drivers/go/current/reference/upgrade/

More pricing sources are listed in [docs/cost-estimate.md](docs/cost-estimate.md).
