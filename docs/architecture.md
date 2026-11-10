# Architecture

## Who owns what

| Repository | Answers | Changed by |
|---|---|---|
| [`infra-live`](https://github.com/guhasourav1990-art/infra-live) | Which cluster hosts the hub, per environment | Platform team |
| **`argocd-platform` (this one)** | How the hub is installed, which add-ons every cluster gets, which clusters are registered, what each product is allowed to do | Platform team |
| [`gitops-apps`](https://github.com/guhasourav1990-art/gitops-apps) | What each product runs | Product teams |

Separating the *control plane* (this repository) from the *workload definitions* (`gitops-apps`) means a product can deploy many times a day without any chance of changing how the hub itself works.

## Components

```mermaid
flowchart TB
    subgraph HUBCLUSTER["Platform EKS cluster of one environment"]
      subgraph ARGO["Namespace argocd"]
        CTRL["Application controller<br/>compares Git with each cluster"]
        REPO["Repo server<br/>renders charts and manifests"]
        SRV["API server and UI"]
        APPSET["ApplicationSet controller<br/>creates Applications from rules"]
        REDIS[("Redis cache")]
      end
      ADDONSON["Add-ons on the hub itself"]
    end
    GIT1[("argocd-platform")] --> REPO
    GIT2[("gitops-apps")] --> REPO
    APPSET --> CTRL
    CTRL -- "assumes an IAM role" --> C1["Product cluster 1"]
    CTRL -- "assumes an IAM role" --> C2["Product cluster 2"]
    USERS(["Engineers via single sign-on"]) --> SRV
```

## The two ApplicationSets

The hub holds two rules that generate every Application. Nobody writes an Application by hand.

### 1. `cluster-addons`: platform add-ons

```mermaid
flowchart LR
    CL["Registered clusters<br/>labelled addons=enabled, env=dev"] --> M(("matrix"))
    FILES["addons/*/addon.yaml<br/>one file per add-on"] --> M
    M --> APPS["One Application for each<br/>cluster and add-on pair"]
    APPS --> VAL["Values: addons/NAME/values.yaml<br/>then values-ENV.yaml if it exists"]
```

Adding a folder under `addons/` installs that add-on on **every** matching cluster. Removing the folder removes it.

### 2. `product-apps`: what products run

```mermaid
flowchart LR
    CL["Registered clusters<br/>labels: env=dev, product=orders"] --> M(("matrix"))
    GIT["gitops-apps folders:<br/>products/orders/*/overlays/dev"] --> M
    M --> APPS["One Application per service<br/>per cluster"]
    APPS --> NS["Deployed to namespace orders<br/>in project orders"]
```

The second generator uses the first generator's labels in its path, so a product's clusters only ever see that product's folders. A product **cannot** deploy another product's services, because it is not in its path, and cannot deploy outside its namespace, because its project forbids it.

## Per-environment behaviour

Both sets are defined once in `hub/base/` and adjusted by a tiny overlay per environment:

| | dev | stage | prod |
|---|---|---|---|
| Which clusters | `env=dev` | `env=stage` | `env=prod` |
| Sync | automatic, self-heal, prune | automatic, self-heal, prune | **manual**, under a change request |
| ArgoCD footprint | one of each | HA Redis | redundant everything, spread across zones |

## How a change flows

```mermaid
sequenceDiagram
    participant Dev as Engineer
    participant Git as gitops-apps
    participant Hub as Hub ArgoCD
    participant Cl as Product cluster
    Dev->>Git: Pull request sets the new image digest
    Git->>Hub: Hub notices the new commit
    Hub->>Hub: ApplicationSet already created the Application
    alt dev or stage
      Hub->>Cl: Syncs automatically
    else prod
      Hub-->>Dev: Shows OutOfSync, waits
      Dev->>Hub: Manual sync under a change request
      Hub->>Cl: Syncs
    end
    Hub-->>Dev: Health and sync status
```

## Failure modes

| What fails | Effect | Detection | Mitigation |
|---|---|---|---|
| Hub cluster down | Running workloads continue; no new deployments or drift repair | Hub health alert from another place | Rebuild from code ([operations](operations.md)); HA in prod |
| Repo server cannot reach Git | Applications cannot refresh | Repo-server error alerts | Retry; mirrored repository for resilience |
| Wrong cluster labels | An add-on or product app goes to the wrong place | Review of registration pull requests; app count alerts | Registration is reviewed like production code |
| Add-on release breaks every cluster | Wide impact | Staged rollout: dev hub first | Roll out dev, stage, prod in order; pin versions |
| Hub credential too powerful | A hub compromise reaches every cluster it manages | Access review | Role-based access, no stored tokens; hub per environment limits reach |
| Prod synced by mistake | Unplanned deployment | Audit log | Manual sync needs sign-in with a permitted group |

## Design principles

1. **Git is the only way in.** Console changes are drift and are healed or flagged.
2. **Generate, do not hand-write.** Rules produce Applications, so adding a cluster or product is data, not code.
3. **Least reach.** A hub per environment, a project per product, namespace-only permissions for products.
4. **Pin everything.** Chart versions, the ArgoCD version and the values are in Git.
