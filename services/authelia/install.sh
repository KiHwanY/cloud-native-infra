#!/bin/bash

set -euo pipefail

NAMESPACE=auth
RELEASE_NAME=authelia
REGISTRY=harbor.local
CHART=oci://${REGISTRY}/helm-chart/authelia
VERSION=0.10.43

echo "[INFO] login registry"
helm registry login ${REGISTRY}

echo "[INFO] install authelia"

helm upgrade --install ${RELEASE_NAME} ${CHART} \
  --version ${VERSION} \
  --namespace ${NAMESPACE} \
  --create-namespace \
  -f values-dev.yaml

echo "[INFO] waiting for deployment"

kubectl rollout status deployment/${RELEASE_NAME} \
  -n ${NAMESPACE} \
  --timeout=300s

echo "[INFO] installed"

kubectl get pods -n ${NAMESPACE}