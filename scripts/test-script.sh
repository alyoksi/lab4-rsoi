#!/usr/bin/env bash
set -euo pipefail

variant=${1:-${VARIANT:-v1}}
deployment=${2:-${DEPLOYMENT_NAME:-bonus-service}}
namespace=${3:-${NAMESPACE:-default}}
environment=$(mktemp)
k=(kubectl -n "$namespace")
replicas=$("${k[@]}" get deployment "$deployment" -o jsonpath='{.spec.replicas}')
restore() {
  rm -f "$environment"
  "${k[@]}" scale deployment "$deployment" --replicas="$replicas"
}
trap restore EXIT
cp "$variant/postman/environment.json" "$environment"
url_args=()
if [[ -n ${BASE_URL:-} ]]; then
  url_args=(--env-var "baseUrl=$BASE_URL")
fi
run_folder() {
  newman run "$variant/postman/collection.json" --folder "$1" --delay-request 100 \
    --environment "$environment" --export-environment "$environment" "${url_args[@]}"
}

run_folder success
for step in 1 2 3 4; do
  if (( step % 2 )); then
    "${k[@]}" scale deployment "$deployment" --replicas=0
    "${k[@]}" wait --for=delete pod -l "app=$deployment" --timeout=2m
  else
    "${k[@]}" scale deployment "$deployment" --replicas=1
    "${k[@]}" rollout status deployment/"$deployment" --timeout=2m
  fi
  run_folder "step$step"
done
