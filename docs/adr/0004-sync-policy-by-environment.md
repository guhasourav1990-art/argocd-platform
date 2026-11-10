# ADR-0004: Automatic sync in dev and stage, manual sync in prod

- **Status:** Accepted
- **Deciders:** platform owner
- **Last reviewed:** 2026-11-10

## Context
Fast feedback matters in lower environments; control and audit matter in production.

## Options
1. **Automatic everywhere.** Fastest, but production changes the moment Git changes.
2. **Manual everywhere.** Safest, slow, and encourages console hotfixes.
3. **Automatic in dev and stage, manual in prod (chosen).**

## Decision
Option 3, set in the per-environment overlay of the hub (`hub/<env>/kustomization.yaml`). Dev and stage: auto-sync, self-heal, prune. Prod: no automatic sync; a permitted person syncs under a change request.

## Consequences
- ✅ Lower environments stay in step with Git without effort.
- ✅ Production changes are deliberate, attributable and tied to a change request.
- ⚠️ Prod shows `OutOfSync` between merge and sync, so alerting must not treat that as an incident.
- ⚠️ Self-heal in lower environments hides manual experiments; engineers must know.
- 🔁 Revisit automatic prod sync for low-risk services once progressive delivery and automatic rollback are trusted.
