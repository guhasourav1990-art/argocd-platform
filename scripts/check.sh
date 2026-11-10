#!/usr/bin/env bash
# One entry point for local and CI checks. Needs: kubectl (for kustomize), helm, ruby (YAML parsing).
# Nothing here touches a cluster. It proves the manifests are well-formed and the charts and values render.
set -euo pipefail
cd "$(dirname "$0")/.."

ARGO_CHART_VERSION="7.6.12"
ARGO_REPO="https://argoproj.github.io/argo-helm"

echo "== every YAML file parses"
ruby -ryaml -e 'bad=0; Dir["**/*.yaml"].sort.each{|f| begin; YAML.load_stream(File.read(f)); rescue => e; bad+=1; puts "BAD #{f}: #{e.message}"; end}; exit(bad.zero? ? 0 : 1)'

for env in dev stage prod; do
  echo "== hub/$env renders with kustomize"
  out="$(kubectl kustomize "hub/$env")"
  grep -q "env: $env" <<<"$out" || { echo "hub/$env does not target env=$env" >&2; exit 1; }
  if [[ "$env" == "prod" ]]; then
    # prod must never auto-sync
    if grep -q "automated:" <<<"$out"; then echo "prod must not auto-sync" >&2; exit 1; fi
  else
    grep -q "automated:" <<<"$out" || { echo "$env should auto-sync" >&2; exit 1; }
  fi
done

for env in dev stage prod; do
  echo "== ArgoCD $ARGO_CHART_VERSION renders for $env"
  rendered="$(helm template argocd argo-cd --repo "$ARGO_REPO" --version "$ARGO_CHART_VERSION" \
    -n argocd -f bootstrap/install/values-common.yaml -f "bootstrap/install/values-$env.yaml")"
  # prod must be highly available: redundant server and repo-server, and redis-ha present
  if [[ "$env" == "prod" ]]; then
    grep -q "redis-ha" <<<"$rendered" || { echo "prod must use redis-ha" >&2; exit 1; }
    servers="$(ruby -ryaml -e 'd=YAML.load_stream(STDIN.read).compact.find{|x| x["kind"]=="Deployment" && x.dig("metadata","name")=="argocd-server"}; puts d.dig("spec","replicas")' <<<"$rendered")"
    [[ "$servers" -ge 2 ]] || { echo "prod server replicas must be >= 2, got $servers" >&2; exit 1; }
  fi
done

echo "== every add-on renders (chart exists at the pinned version, values are valid)"
for dir in addons/*/; do
  name="$(basename "$dir")"
  repo="$(awk '/repoURL:/{print $2}' "$dir/addon.yaml")"
  chart="$(awk '/chart:/{print $2}' "$dir/addon.yaml")"
  version="$(awk '/version:/{print $2}' "$dir/addon.yaml")"
  ns="$(awk '/namespace:/{print $2}' "$dir/addon.yaml")"
  values=(-f "$dir/values.yaml")
  for extra in "$dir"/values-*.yaml; do [[ -e "$extra" ]] && values+=(-f "$extra"); done
  # The ApplicationSet passes clusterName to every add-on; do the same here.
  helm template "$name" "$chart" --repo "$repo" --version "$version" -n "$ns" --set clusterName=example-cluster "${values[@]}" >/dev/null
  echo "   ok  $name $chart $version"
done

echo "ALL CHECKS PASSED"
