#!/usr/bin/env bash
# Installs the hub ArgoCD for ONE environment, then hands control to Git by applying that environment's hub folder.
# Usage: bootstrap/install/install.sh <dev|stage|prod> <expected-kubectl-context>
# Run it once per hub. Afterwards, ArgoCD manages itself and everything else from Git.
set -euo pipefail

ENV="${1:?usage: install.sh <dev|stage|prod> <expected-kubectl-context>}"
EXPECTED_CONTEXT="${2:?pass the kubectl context you expect to be connected to}"
CHART_VERSION="7.6.12"

case "$ENV" in dev|stage|prod) ;; *) echo "environment must be dev, stage or prod" >&2; exit 1;; esac

# Guard against the classic mistake: installing into the wrong cluster.
CURRENT="$(kubectl config current-context)"
if [[ "$CURRENT" != "$EXPECTED_CONTEXT" ]]; then
  echo "Connected to '$CURRENT' but expected '$EXPECTED_CONTEXT'. Refusing to continue." >&2
  exit 1
fi

cd "$(dirname "$0")/../.."

echo "== Installing ArgoCD $CHART_VERSION into the hub for '$ENV'"
helm upgrade --install argocd argo-cd \
  --repo https://argoproj.github.io/argo-helm \
  --version "$CHART_VERSION" \
  --namespace argocd --create-namespace \
  -f bootstrap/install/values-common.yaml \
  -f "bootstrap/install/values-${ENV}.yaml" \
  --wait

echo "== Applying the hub definition from Git for '$ENV' (projects, add-on set, application set)"
kubectl apply -k "hub/${ENV}"

echo "== Done. Next: register product clusters (docs/cluster-registration.md)."
