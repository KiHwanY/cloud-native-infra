#!/bin/bash

set -e

NAMESPACE=cert-manager
RELEASE_NAME=cert-manager
CHART=oci://harbor.local/helm-chart/cert-manager
VERSION=v1.18.2

echo "[INFO] Installing cert-manager..."

helm install ${RELEASE_NAME} ${CHART} \
  --version ${VERSION} \
  --namespace ${NAMESPACE} \
  --create-namespace \
  -f values-dev.yaml \
  --set crds.enabled=true

echo "[INFO] Waiting for Pods..."

kubectl wait \
  --for=condition=Available \
  deployment/cert-manager \
  -n ${NAMESPACE} \
  --timeout=300s

kubectl wait \
  --for=condition=Available \
  deployment/cert-manager-webhook \
  -n ${NAMESPACE} \
  --timeout=300s

kubectl wait \
  --for=condition=Available \
  deployment/cert-manager-cainjector \
  -n ${NAMESPACE} \
  --timeout=300s

echo "[INFO] Installed."

kubectl get pods -n ${NAMESPACE}