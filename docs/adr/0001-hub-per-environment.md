# ADR-0001: One hub ArgoCD per environment, hosted on that environment's platform cluster

- **Status:** Accepted
- **Deciders:** platform owner
- **Last reviewed:** 2026-11-10

## Context
Many product clusters need continuous delivery. Where the controller runs decides blast radius, credentials and operational load.

## Options
1. **A controller in every cluster** (each pulls from Git). No inbound access to clusters, but many controllers to upgrade and no single view.
2. **One global hub for all environments.** One thing to run, but a compromise or mistake reaches dev, stage and prod together.
3. **A hub per environment (chosen).** The dev hub manages dev clusters; stage and prod likewise.

## Decision
Option 3. Each hub runs on that environment's platform EKS cluster.

## Consequences
- ✅ A dev mistake or compromise cannot reach prod. Each hub gets controls matching its environment.
- ✅ Three hubs to upgrade instead of hundreds of controllers.
- ⚠️ Each hub holds reach into many clusters: use role-based access, never stored tokens, and keep human access small.
- ⚠️ If a hub is down, running workloads continue but deployments pause: HA in prod and a rehearsed rebuild.
- 🔁 Revisit when a regional split (a hub per region) is needed for latency or sovereignty.
