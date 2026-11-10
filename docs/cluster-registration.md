# Cluster registration

Registering a product cluster tells its environment's hub: "manage this cluster, it belongs to this product." It is done by pull request, and it involves **no stored password or token**.

## How the hub reaches a cluster

```mermaid
sequenceDiagram
    participant Hub as Hub ArgoCD (platform account)
    participant STS as AWS identity service
    participant Role as ArgoCDClusterAccess role (product account)
    participant API as Product cluster API
    Hub->>STS: Assume the product account's role (using the hub's own workload identity)
    STS-->>Hub: Short-lived credentials
    Hub->>API: Calls with a token derived from those credentials
    API->>API: Maps the role to a Kubernetes group and checks RBAC
    API-->>Hub: Allowed actions only
```

| Old way | This way |
|---|---|
| A service-account token copied into a Secret, valid for years | A role the hub assumes; credentials last minutes |
| Token rotation is a manual project nobody does | Nothing to rotate |
| A leaked token works from anywhere | A leaked credential expires; the role can only be assumed by the hub |

## What a product cluster needs

1. **A role in the product account**, `ArgoCDClusterAccess`, trusted only by the hub's workload-identity role for the **same environment**.
2. **A cluster access mapping** that maps that role to a Kubernetes group.
3. **RBAC for the group.** ArgoCD needs broad rights to apply manifests; scope them as tightly as your add-ons allow. Product apps are further limited by their ArgoCD project (namespace only, no cluster-scoped kinds).
4. **Network path** from the hub to the cluster's API endpoint (the shared VPC and the private endpoint make this a routing question, not an internet one).

## The registration file

Copy `clusters/_template/cluster.yaml` to `clusters/<env>/<cluster>.yaml` and fill in:

| Field | Meaning |
|---|---|
| `labels.env` | Which environment's hub manages it. The dev hub ignores `env=prod` clusters. |
| `labels.product` | Which product owns it. Drives which `gitops-apps` folders deploy there. |
| `labels.addons: enabled` | Install the platform add-ons. |
| `stringData.server` | The cluster's API endpoint. |
| `config.awsAuthConfig.roleARN` | The role the hub assumes. |
| `config.tlsClientConfig.caData` | The cluster's public certificate authority (safe to store). |

Then open a pull request. A platform reviewer checks: right environment label, right product label, right role.

## Mistakes that matter

| Mistake | Consequence | Prevention |
|---|---|---|
| `env` label wrong | A prod cluster is managed by the dev hub | Review; the hub for an environment only accepts files under `clusters/<env>/` by convention |
| Missing `product` label | No product apps generated (add-ons still install) | The check script and review |
| Role trusted by another environment's hub | Cross-environment reach | Trust the hub of the same environment only |
| `insecure: true` in the TLS config | Man-in-the-middle risk | Never; use `caData` |

## Removing a cluster

1. Delete its file in a pull request: the hub stops managing it and generated Applications are cleaned up.
2. Remove the `ArgoCDClusterAccess` role and cluster access mapping in the product account.
3. Decommission the cluster itself through the product's infrastructure repository.
