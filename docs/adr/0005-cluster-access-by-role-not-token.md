# ADR-0005: The hub reaches clusters by assuming a role, with no stored tokens

- **Status:** Accepted
- **Deciders:** platform owner
- **Last reviewed:** 2026-11-10

## Context
A hub that manages many clusters needs credentials for each. A copied service-account token is simple, but it is long-lived, easy to leak and rarely rotated.

## Options
1. **Static service-account tokens in cluster secrets.** Simple. Long-lived.
2. **Role assumption through the cloud identity service (chosen).** Credentials are short-lived and derived at call time.
3. **A per-cluster agent that pulls.** No hub access to clusters at all, but many controllers.

## Decision
Option 2. The cluster registration holds only the role name and the cluster's public certificate authority. The role in each product account trusts only the hub of the same environment.

## Consequences
- ✅ Nothing to rotate or leak.
- ✅ Reach is limited by the role trust and by cluster RBAC.
- ⚠️ A role and a cluster access mapping must exist in every product account before registration.
- ⚠️ A compromised hub can still act through its role: hub per environment, small human access, audit.
- 🔁 Revisit option 3 for highly regulated clusters that must not accept inbound management.
