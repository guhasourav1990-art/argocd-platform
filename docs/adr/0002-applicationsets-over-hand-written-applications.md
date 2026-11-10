# ADR-0002: Generate Applications with ApplicationSets; never write them by hand

- **Status:** Accepted
- **Deciders:** platform owner
- **Last reviewed:** 2026-11-10

## Context
The number of Applications is clusters x add-ons plus clusters x services. Hand-writing them multiplies work and drifts.

## Options
1. **Hand-written Applications** in a folder (app-of-apps). Simple to read, grows linearly with effort.
2. **ApplicationSets with generators (chosen).** Rules turn data (registered clusters, add-on files, service folders) into Applications.
3. **A custom controller or script.** Flexible, more to maintain.

## Decision
Option 2. Two sets: `cluster-addons` (clusters x add-on files) and `product-apps` (clusters x the product's service folders).

## Consequences
- ✅ Adding a cluster, an add-on or a service is adding data, not code.
- ✅ A product's clusters see only that product's folders, enforced by the generator path.
- ⚠️ Generated Applications are harder to read than static ones; the naming convention `<cluster>-<addon>` and `<service>-<env>` keeps them searchable.
- ⚠️ The matrix generator referencing the parent's labels is rendered but not yet proven on a live hub 🎯.
- 🔁 Revisit if generators become hard to reason about; app-of-apps is the fallback for small estates.
