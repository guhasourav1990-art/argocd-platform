# Add-ons

Add-ons are the cluster-wide components every cluster needs before a product can run well. The platform installs them the same way everywhere, so product teams never do.

## How an add-on is defined

One folder, two kinds of file:

```
addons/cert-manager/
├── addon.yaml          chart, repository, pinned version, namespace
├── values.yaml         settings for every environment
└── values-prod.yaml    optional: only what differs in an environment
```

```yaml
# addon.yaml
addon:
  name: cert-manager
  repoURL: https://charts.jetstack.io
  chart: cert-manager
  version: v1.15.3
  namespace: cert-manager
```

## The catalogue

| Add-on | Problem it solves | Without it | Notes |
|---|---|---|---|
| **aws-load-balancer-controller** | Turns Ingress and Service objects into real load balancers | Every team scripts its own load balancer; inconsistent security | Needs a role per cluster (workload identity); gets `clusterName` automatically |
| **external-secrets** | Copies secrets from the cloud secret store into the cluster | Secrets pasted into manifests or created by hand | The secret value never lives in Git |
| **cert-manager** | Issues and renews TLS certificates | Certificates expire at 3 a.m. | Pairs with a certificate issuer chosen per environment |
| **metrics-server** | Supplies CPU and memory metrics | Horizontal autoscaling cannot work | Tiny, essential |
| **kyverno** | Admission policy: refuses workloads that break the rules | Rules live in a document nobody enforces | Prod runs three admission replicas: if it is down, deployments stop |
| **argo-rollouts** | Canary and blue-green releases with automatic analysis | Releases are all-or-nothing | Used with the progressive delivery strategy |

## How to add one

1. Create `addons/<name>/addon.yaml` with the chart, the exact version and the namespace.
2. Add `values.yaml` (and `values-<env>.yaml` only where an environment differs).
3. Add the chart repository to `sourceRepos` in `hub/base/appproject-platform-addons.yaml`.
4. Run `scripts/check.sh`: it confirms the chart exists at that version and the values render.
5. Open a pull request. Merge to dev first, watch, then stage, then prod. The sync policy of each hub does the rest.

## How to upgrade one

```mermaid
flowchart LR
    B["Bump version in addon.yaml"] --> C["scripts/check.sh<br/>chart renders"]
    C --> PR["Pull request"]
    PR --> D["dev hub syncs automatically"] --> W1{"Healthy for a day?"}
    W1 -- "yes" --> S["stage hub syncs"] --> W2{"Healthy?"}
    W2 -- "yes" --> P["prod: manual sync"]
    W1 -- "no" --> R["Revert the commit"]
```

All environments read the same branch, so to stage the rollout, use a **per-environment version file** (add `values-<env>.yaml` pinning an image tag) or move prod to a release branch. The simplest honest pattern for a small platform is to merge the bump, let dev and stage sync, and make prod's manual sync the gate.

## Rules

- **Pin exact versions.** Never `latest` or a range.
- **One owner.** The platform team; the project for add-ons is deliberately broad.
- **Replicas in prod.** Anything on the deployment path (admission controllers, ingress) runs more than one copy.
- **No secrets in values.** Use workload identity and the secrets add-on.
- **Remove what you do not use.** Every add-on is something to upgrade and secure.
