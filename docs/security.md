# Security

The hub can change every cluster it manages, so it is among the most sensitive systems in the platform. Treat it like the identity provider.

## Threat map

```mermaid
flowchart LR
    subgraph IN["Ways in"]
      U1["A stolen engineer login"]
      U2["A malicious pull request"]
      U3["A compromised chart or image"]
      U4["A leaked cluster credential"]
    end
    HUB["Hub ArgoCD"]
    subgraph OUT["What an attacker would want"]
      O1["Deploy their own workload"]
      O2["Read secrets"]
      O3["Reach other environments"]
    end
    U1 --> HUB
    U2 --> HUB
    U3 --> HUB
    U4 --> HUB
    HUB --> O1
    HUB --> O2
    HUB --> O3
```

| Threat | Control in this repository |
|---|---|
| Stolen login | Single sign-on only; the built-in admin account is disabled after first use; short sessions; groups map to roles |
| Malicious pull request | Pull requests with required review; owners on `hub/`, `addons/`, `clusters/`; checks must pass |
| Compromised chart | Exact version pins; charts from named repositories listed in the project; upgrades go dev first |
| Leaked cluster credential | No stored cluster tokens: the hub assumes a role ([cluster registration](cluster-registration.md)) |
| Reach into other environments | A hub per environment; the role in each product account trusts only that environment's hub |
| Secrets read through the hub | The hub never holds secret values: secrets are synced from the cloud store inside each cluster |
| A web shell into workloads | Terminal feature turned off in the configuration |

## Permissions model

```mermaid
flowchart TB
    subgraph PEOPLE["People"]
      PA["platform-admins"]
      RM["release-managers"]
      EV["everyone else"]
    end
    PA -- "role: admin" --> ALL["Everything on this hub"]
    RM -- "role: release-manager" --> SYNC["View and sync applications"]
    EV -- "default: read-only" --> VIEW["View only"]
```

| Layer | Controls |
|---|---|
| **Hub roles** (RBAC policy in the config) | Who can view, sync, or administer |
| **Projects** | What a product's applications may deploy and where: allowed repository, namespace only, no cluster-scoped kinds |
| **Cluster RBAC** | What the hub's role can do on each cluster |
| **Admission policy** (add-on) | What may run at all: no root, no `latest` tags, required labels |

## Exposure

- The UI sits behind an **internal** load balancer. It is not on the public internet.
- TLS ends at the load balancer; traffic inside the cluster is HTTP between pods. If your policy requires encryption inside the cluster, turn on in-cluster TLS.

## Secrets

- **None in this repository.** The cluster file holds only public information (endpoint, certificate authority, role name).
- The single sign-on client secret is referenced as `$oidc.clientSecret` and stored in the hub's secret, created from the secret store.
- A secret scan runs on every push and in history.

## Auditing

| Question | Answer from |
|---|---|
| Who synced production, and when? | Hub audit events and the Git history of the change |
| Who changed an add-on? | Pull request history |
| What does this cluster run right now? | The Application state, compared with Git |

## Break-glass

If single sign-on is down, a short-lived, audited break-glass path must exist: a documented procedure with a named approver, used only for recovery, followed by a review. Test it twice a year; an untested break-glass is a rumour.

## Checklist before a hub goes live

- [ ] Admin account disabled, initial secret deleted
- [ ] Single sign-on tested for each group
- [ ] Default role is read-only
- [ ] Terminal feature off
- [ ] UI reachable only from the internal network
- [ ] Cluster access uses roles, not tokens
- [ ] Each product has its own project with a namespace-only scope
- [ ] Secret scan clean on the repository and its history
- [ ] Break-glass procedure written and tested
