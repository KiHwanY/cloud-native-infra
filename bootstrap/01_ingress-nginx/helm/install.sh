#!/bin/bash
set -euo pipefail

NAMESPACE=ingress-nginx
RELEASE_NAME=ingress-nginx
REGISTRY=harbor.local

echo "[INFO] login registry"
helm registry login $REGISTRY

echo "[INFO] install ingress-nginx"
helm upgrade --install $RELEASE_NAME \
  oci://$REGISTRY/helm-chart/ingress-nginx \
  --namespace $NAMESPACE \
  --create-namespace \
  -f values.yaml

echo "[INFO] done"