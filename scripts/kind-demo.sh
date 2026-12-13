#!/usr/bin/env bash
# Runs the real dev hub on a throwaway kind cluster and lets it deploy a product from gitops-apps.
# Needs: Docker running, kind, kubectl, helm. Optional: gh (for a token while the repos are private).
# Usage: scripts/kind-demo.sh up | down
# Output of `up` is saved to docs/kind-demo-output.txt so the run can be shown, not just described.
set -euo pipefail
cd "$(dirname "$0")/.."

CLUSTER="argocd-demo"
CONTEXT="kind-${CLUSTER}"
OUT="docs/kind-demo-output.txt"

wait_for() { # wait_for <seconds> <description> <command...>
  local secs="$1" what="$2"; shift 2
  for _ in $(seq 1 "$secs"); do "$@" >/dev/null 2>&1 && return 0; sleep 1; done
  echo "timed out waiting for: $what" >&2; return 1
}

up() {
  for tool in docker kind kubectl helm; do command -v "$tool" >/dev/null || { echo "missing: $tool" >&2; exit 1; }; done
  docker info >/dev/null 2>&1 || { echo "Docker is not running" >&2; exit 1; }

  echo "== $(date -u +%Y-%m-%dT%H:%MZ) kind cluster '$CLUSTER'"
  kind get clusters | grep -qx "$CLUSTER" || kind create cluster --name "$CLUSTER" --wait 120s
  kubectl config use-context "$CONTEXT" >/dev/null

  echo "== install the dev hub with the real installer (context guard included)"
  bootstrap/install/install.sh dev "$CONTEXT" | grep -v '^$'

  token="${GITHUB_TOKEN:-$(gh auth token 2>/dev/null || true)}"
  if [[ -n "$token" ]]; then
    echo "== repository credentials for github.com/guhasourav1990-art (needed while the repos are private)"
    kubectl -n argocd create secret generic demo-repo-creds \
      --from-literal=type=git --from-literal=url=https://github.com/guhasourav1990-art \
      --from-literal=username=x-access-token --from-literal=password="$token" \
      --dry-run=client -o yaml \
      | kubectl label --local -f - argocd.argoproj.io/secret-type=repo-creds -o yaml \
      | kubectl apply -f - >/dev/null
  else
    echo "== no GitHub token found: fine once the repos are public"
  fi
  unset token

  echo "== demo hub: same projects and ApplicationSets, product apps pointed at the local overlay"
  kubectl apply -k demo/kind
  kubectl apply -f demo/kind/in-cluster.yaml

  echo "== waiting for the ApplicationSet to generate the orders application"
  wait_for 120 "application api-local" kubectl -n argocd get application api-local
  echo "== waiting for sync and health"
  wait_for 300 "api-local Synced" bash -c \
    "[[ \$(kubectl -n argocd get application api-local -o jsonpath='{.status.sync.status}') == Synced ]]"
  wait_for 300 "api-local Healthy" bash -c \
    "[[ \$(kubectl -n argocd get application api-local -o jsonpath='{.status.health.status}') == Healthy ]]"

  echo "== result"
  kubectl -n argocd get applicationsets
  kubectl -n argocd get applications -o custom-columns=NAME:.metadata.name,SYNC:.status.sync.status,HEALTH:.status.health.status,REVISION:.status.sync.revision
  kubectl -n orders get deploy,pods,svc,pdb 2>/dev/null || kubectl -n orders get deploy,pods,svc

  echo "== self-heal: delete the deployment by hand and watch ArgoCD put it back"
  kubectl -n orders delete deploy api --wait=true
  wait_for 120 "deployment recreated by ArgoCD" kubectl -n orders get deploy api
  kubectl -n orders rollout status deploy/api --timeout=120s
  echo "== done $(date -u +%Y-%m-%dT%H:%MZ). Remove with: scripts/kind-demo.sh down"
}

case "${1:-up}" in
  up) mkdir -p docs; up 2>&1 | tee "$OUT"; echo "saved: $OUT" ;;
  down) kind delete cluster --name "$CLUSTER" ;;
  *) echo "usage: $0 up|down" >&2; exit 2 ;;
esac
