# ADR-0003: Add-ons are one folder each: a pinned chart and values

- **Status:** Accepted
- **Deciders:** platform owner
- **Last reviewed:** 2026-11-10

## Context
Every cluster needs the same cluster-wide components. Installing them by hand creates inconsistent clusters and unreviewed upgrades.

## Options
1. **Install by hand or script per cluster.** Fast once, inconsistent forever.
2. **One hand-written Application per add-on per cluster.** Consistent, but many files.
3. **A folder per add-on read by an ApplicationSet (chosen).**

## Decision
Option 3. `addons/<name>/addon.yaml` pins chart, repository, exact version and namespace. `values.yaml` applies everywhere; `values-<env>.yaml` only where an environment differs.

## Consequences
- ✅ Adding an add-on is a reviewed pull request, applied everywhere consistently.
- ✅ The check script proves each pinned version exists and its values render.
- ⚠️ All environments read the same branch, so staged rollouts rely on sync policy (prod is manual) rather than separate branches.
- 🔁 Move to per-environment release branches if staged add-on rollouts must be stricter.
