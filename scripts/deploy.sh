#!/usr/bin/env bash
set -euo pipefail

namespace=${NAMESPACE:-test}
: "${IMAGE_PREFIX:?set the image prefix including its trailing separator}"
: "${IMAGE_TAG:?set the image tag}"
kubectl create namespace "$namespace" --dry-run=client -o yaml | kubectl apply -f -
k=(kubectl -n "$namespace")

if [[ -z "$("${k[@]}" get secret booking-db --ignore-not-found -o name)" ]]; then
  (
    echo "admin-password=$(openssl rand -hex 24)"
    for db in flights tickets privileges; do
      password=$(openssl rand -hex 24)
      echo "$db-password=$password"
      echo "$db-url=postgresql://$db:$password@postgres:5432/$db"
    done
  ) | "${k[@]}" create secret generic booking-db --from-env-file=/dev/stdin
fi
"${k[@]}" apply -f k8s/postgres.yaml
"${k[@]}" rollout status statefulset/postgres --timeout=5m
for service in flight-service ticket-service bonus-service gateway; do
  helm upgrade --install "$service" helm/service -n "$namespace" \
    -f "helm/values/$service.yaml" \
    --set-string "image=${IMAGE_PREFIX}${service}:${IMAGE_TAG}" \
    --set-string "ingress.className=${INGRESS_CLASS:-}" \
    --set-string "ingress.host=${INGRESS_HOST:-}" --wait --timeout 5m
done
