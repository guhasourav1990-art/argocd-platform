# argocd-platform

The **GitOps control plane**, built from scratch: a hub ArgoCD per environment, the add-ons every cluster needs, project boundaries for each product, and a safe way to register product clusters. Everything is installed and changed through Git.

> Original and generic. Accounts, domains and group names are placeholders. See [Verified status](#verified-status).

## The idea

```mermaid
flowchart TB
    subgraph DEVENV["dev environment"]
      HD["Hub ArgoCD<br/>on the dev platform EKS"] --> DP1["Product cluster: orders-dev"]
      HD --> DP2["Product cluster: billing-dev"]
    end
    subgraph STGENV["stage environment"]
      HS["Hub ArgoCD<br/>on the stage platform EKS"] --> SP1["orders-stage"]
      HS --> SP2["billing-stage"]
    end
    subgraph PRDENV["prod environment"]
      HP["Hub ArgoCD<br/>on the prod platform EKS"] --> PP1["orders-prod"]
      HP --> PP2["billing-prod"]
    end
    GITA[("argocd-platform<br/>how the hub and add-ons are set up")] --> HD
    GITA --> HS
    GITA --> HP
    GITB[("gitops-apps<br/>what products run")] --> HD
    GITB --> HS
    GITB --> HP
```

**One hub per environment.** The dev hub manages only dev product clusters; stage and prod likewise. A dev mistake cannot reach prod, and each hub can have the controls its environment deserves.

## Why this exists

| Without a hub | With this repository |
|---|---|
| Every cluster installs and upgrades its own controller | One hub per environment, upgraded once |
| Add-ons (load balancer controller, certificates, secrets) installed by hand, differently each time | A folder per add-on: add it once, every cluster gets it |
| A new product waits for someone to wire its deployment | Register the cluster by pull request; its apps appear |
| A product can deploy anywhere | A project per product limits what and where |
| Prod deploys automatically like dev | Prod is manual under a change request, by configuration |

## What is here

```
bootstrap/install/     Helm values per environment and the one-time install script
hub/base/              the hub definition: add-on project, add-on set, product-apps set
hub/dev|stage|prod/    overlays: which environment, and its sync policy
addons/<name>/         addon.yaml (chart, pinned version, namespace) and values
clusters/_template/    how a product cluster is registered (no stored tokens)
projects/              one project per product
docs/                  architecture, bootstrap, add-ons, registration, security, operations, decisions
scripts/check.sh       renders everything and checks the rules
```

## Read in this order

| # | Page | You learn |
|---|---|---|
| 1 | [Architecture](docs/architecture.md) | How the hub, the two ApplicationSets and the repos fit together |
| 2 | [Bootstrap from scratch](docs/bootstrap-from-scratch.md) | The exact order: cluster, install, hub definition, add-ons, first cluster, first app |
| 3 | [Add-ons](docs/addons.md) | Each add-on, the problem it solves, how to add one |
| 4 | [Cluster registration](docs/cluster-registration.md) | How a product cluster joins its hub without a stored credential |
| 5 | [Security](docs/security.md) | Sign-in, permissions, projects, secrets |
| 6 | [Operations](docs/operations.md) | Upgrades, backup, disaster recovery, monitoring, troubleshooting |
| 7 | [Decisions](docs/adr/) | The trade-offs |

## Related repositories

[`infra-live`](https://github.com/guhasourav1990-art/infra-live) creates the hub cluster · [`gitops-apps`](https://github.com/guhasourav1990-art/gitops-apps) holds what products run · [`aws-landing-zone`](https://github.com/guhasourav1990-art/aws-landing-zone) provides accounts and network · [`example-product`](https://github.com/guhasourav1990-art/example-product) shows a team's side.

## Verified status

| Claim | Evidence | State |
|---|---|---|
| Every manifest parses; each hub renders with the right environment and sync policy (prod never auto-syncs) | `scripts/check.sh` | ✅ run locally |
| ArgoCD 7.6.12 renders per environment; prod is highly available (redundant server, HA Redis) | `scripts/check.sh` | ✅ run locally |
| All six add-on charts exist at their pinned versions and their values render | `scripts/check.sh` | ✅ run locally |
| Installed on a real cluster; ApplicationSets generate the expected applications | `scripts/kind-demo.sh` (local kind cluster) | 🎯 demo written, not yet run |
| Matrix generator referencing the parent cluster's labels works as written | rendered only | 🎯 needs a live hub to confirm |
| CI green on GitHub | [ci workflow](https://github.com/guhasourav1990-art/argocd-platform/actions/workflows/ci.yml) | ✅ ran in CI, green on main |

## Known gaps (on purpose, visible)

- **Not yet run on a cluster.** `scripts/kind-demo.sh up` installs the real dev hub on a local kind cluster, lets it deploy `orders` from gitops-apps, proves self-heal, and saves the run to `docs/kind-demo-output.txt`. It is written and lint-clean, not yet run.
- **Hub backup and tested recovery** are described ([operations](docs/operations.md)), not rehearsed.
- **Policies** (for the admission controller) are installed but no rule set is included yet.
- **Single sign-on** is configured with placeholders; a real identity provider is needed.

## License

MIT
