#!/bin/bash

set -euo pipefail

NAMESPACE=auth
RELEASE_NAME=authelia
REGISTRY=harbor.local
CHART=oci://${REGISTRY}/helm-chart/authelia
VERSION=0.10.43

echo "[INFO] login registry"
helm registry login ${REGISTRY}

echo "[INFO] apply configmap (manifests)"
kubectl apply -f ../manifests/10_configmap.yaml

# (선택) ingress 파일 있으면 적용
if [ -f ../manifests/20_ingress.yaml ]; then
  echo "[INFO] apply ingress"
  kubectl apply -f ../manifests/20_ingress.yaml
fi

echo "[INFO] install authelia (helm - pod only)"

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