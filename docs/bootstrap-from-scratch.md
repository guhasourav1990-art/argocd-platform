# Bootstrap from scratch

How to get from "nothing" to "a product's application is running on its own cluster" for **one environment**. Repeat for dev, then stage, then prod.

```mermaid
flowchart TB
    A["1. Accounts and shared network<br/>aws-landing-zone"] --> B["2. Hub cluster exists<br/>infra-live creates the platform EKS"]
    B --> C["3. Install ArgoCD once<br/>bootstrap/install/install.sh"]
    C --> D["4. Hub definition applied<br/>hub/ENV: projects and the two ApplicationSets"]
    D --> E["5. Replace the first-day admin login<br/>single sign-on"]
    E --> F["6. Label the hub's own entry<br/>add-ons install on the hub"]
    F --> G["7. Register a product cluster<br/>pull request"]
    G --> H["8. Add-ons appear on it<br/>automatically"]
    H --> I["9. The product's apps appear<br/>from gitops-apps"]
    I --> J["10. Verify"]
```

## Before you start

| Need | From |
|---|---|
| A platform account, shared VPC and state bucket for the environment | [`aws-landing-zone`](https://github.com/guhasourav1990-art/aws-landing-zone) |
| The platform EKS cluster | [`infra-live`](https://github.com/guhasourav1990-art/infra-live) (`envs/<env>`) |
| `kubectl`, `helm`, and permission to reach the hub cluster | your engineer role |

## Steps

### 1 to 2. Accounts and the hub cluster
Done by the other repositories. Confirm: `aws eks describe-cluster --name <hub cluster>` shows `ACTIVE`.

### 3. Connect, then install ArgoCD once

```bash
aws eks update-kubeconfig --name <hub-cluster> --alias <hub-context>
bootstrap/install/install.sh dev <hub-context>
```

The script refuses to continue if your current context is not the one you named. That one guard prevents installing into the wrong cluster. It then installs the pinned chart with `values-common.yaml` plus `values-<env>.yaml`.

### 4. The hub definition

The same script applies `hub/<env>`: the platform add-on project, one project per product, and the two ApplicationSets. From this point ArgoCD reconciles the platform from Git.

### 5. Retire the first-day admin login

A fresh install has a generated admin password. Use it once to confirm the UI is reachable, then:

1. Confirm single sign-on works for a member of the platform group.
2. Disable the built-in admin account (`admin.enabled: "false"` in the config).
3. Delete the initial-admin secret.

Never paste the generated password into chat, tickets or Git.

### 6. Let add-ons install on the hub itself

Copy `clusters/_template/hub-cluster.yaml`, set `env`, and apply through the normal pull request. The add-on set now installs the add-ons on the hub cluster too.

### 7. Register a product cluster

Follow [cluster registration](cluster-registration.md). A pull request adds one file describing the cluster, its environment and its product.

### 8 to 9. Everything else appears

- The add-on set creates one Application per add-on on the new cluster.
- The product-apps set looks in `gitops-apps` under `products/<product>/*/overlays/<env>` and creates one Application per service.

### 10. Verify

| Check | Expected |
|---|---|
| `kubectl -n argocd get pods` | All components running; prod shows redundant copies |
| Applications named `<cluster>-<addon>` | One per add-on, `Synced` and `Healthy` |
| Applications named `<service>-<env>` | One per service, in the product's project |
| Prod applications | `OutOfSync` is normal until a person syncs |
| A deliberate drift (scale a deployment by hand in dev) | ArgoCD puts it back |

## If something goes wrong

| Symptom | Likely cause |
|---|---|
| Add-on Application stays `Unknown` | The chart repository is missing from the project's `sourceRepos` |
| No product apps appear | The cluster is missing `product` or `env` labels, or the folder path does not match `products/<product>/<service>/overlays/<env>` |
| Cluster shows `Unknown` | The hub's role cannot assume the product cluster role, or the cluster does not map that role to a Kubernetes group |
| Installation refused | Your `kubectl` context does not match the name you passed (working as designed) |

## Teardown

Delete the ApplicationSets first (this removes generated Applications), then the hub namespace. Never delete the namespace first: finalizers can leave add-ons orphaned on product clusters.
