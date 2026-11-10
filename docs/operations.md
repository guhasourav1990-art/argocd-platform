# Operations

## What the hub holds, and what happens if it is lost

```mermaid
flowchart LR
    subgraph GITSIDE["In Git: recoverable by definition"]
      A1["Hub definition"]
      A2["Add-ons and values"]
      A3["Cluster registrations"]
      A4["Product workloads"]
    end
    subgraph HUBSIDE["Only in the hub"]
      B1["Live sync status and history"]
      B2["Single sign-on client secret"]
      B3["Manually created settings (avoid these)"]
    end
    A1 --> REBUILD["Rebuild the hub from code"]
    A2 --> REBUILD
    A3 --> REBUILD
    A4 --> REBUILD
```

**The hub is cattle, not a pet.** If everything that matters is in Git, a lost hub is rebuilt, not restored. Running workloads keep running while the hub is down; only new deployments and drift repair pause.

## Rebuild runbook (hub lost)

1. Confirm the hub cluster exists (otherwise recreate it from `infra-live`).
2. Run `bootstrap/install/install.sh <env> <context>`.
3. Re-create the single sign-on client secret from the secret store.
4. Wait: the registration files re-register clusters; the ApplicationSets re-create every Application.
5. Prod: applications show `OutOfSync` until sync is requested; confirm status matches what Git declares.
6. Verify with the [bootstrap checks](bootstrap-from-scratch.md#10-verify).

**Target:** practise this once per environment per quarter. A recovery nobody rehearsed will take longer than the document says. 🎯 Not yet rehearsed.

## Upgrades

| Item | Cadence | How |
|---|---|---|
| ArgoCD chart | Each minor release, after reading the notes | Bump the version in `install.sh` and the check script, run the check, apply to dev, wait, then stage, then prod |
| Add-ons | As releases arrive | [Add-on upgrade flow](addons.md#how-to-upgrade-one) |
| Kubernetes version of the hub cluster | With the platform's cluster upgrade cycle | Through `infra-live`, dev first |

Always upgrade **one environment at a time, dev first**, and never combine an ArgoCD upgrade with an add-on upgrade in the same change.

## Monitoring (what to alert on)

| Signal | Alert when | Why |
|---|---|---|
| Hub components healthy | A pod is not ready for five minutes | Deployments are paused |
| Sync failures | An application fails to sync repeatedly | A bad change or a broken cluster |
| `OutOfSync` for long | In dev or stage, out of sync more than an hour | Auto-sync is not working |
| Repo server errors | Rate above a small threshold | Git or chart access is failing |
| Cluster connection | Any registered cluster `Unknown` | The hub's role or the network path broke |
| Application count | Sharp drop | A rule or label change removed applications |
| Controller queue | Growing | Time to add controller shards |

Metrics are switched on for every component in the values files; scrape them with the platform's observability stack.

## Scaling

| Pressure | Response |
|---|---|
| Many clusters or applications slow the controller | Add controller replicas (shards) in `values-prod.yaml` |
| Slow chart rendering | More repo-server replicas |
| Huge repositories | Mirror the repository, narrow the path of each Application |
| Large number of products | Keep one ApplicationSet; do not hand-write Applications |

## Backups

Git is the backup for everything declarative. Back up only what Git does not hold: the single sign-on client secret (in the secret store) and an export of hub settings that were changed outside Git (the aim is none). Run the export weekly and compare to Git; any difference is drift to fix.

## Troubleshooting

| Symptom | First look | Likely fix |
|---|---|---|
| An Application stays `OutOfSync` in prod | Expected | Sync under a change request |
| `ComparisonError` | Application details, repo-server logs | Manifest does not render; fix in Git |
| `permission denied` on a cluster | Cluster registration role and group mapping | Role trust or access mapping |
| Add-on missing on one cluster | That cluster's labels | Add `addons: enabled` |
| A product's app is in the wrong cluster | Cluster `product` and `env` labels | Correct the registration |
| Pods keep restarting after an add-on bump | Add-on release notes | Roll back the version in Git |

## Runbook habits

- Every alert links to the section of this page that handles it.
- Every change to the hub is a pull request, including emergency ones (merged after, if truly urgent, and reviewed the next day).
- Keep the list of who may sync prod short and reviewed quarterly.
