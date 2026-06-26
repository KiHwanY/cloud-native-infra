#!/bin/bash
# Velero Helm OCI 설치 스크립트
# Kubernetes: v1.30.14
# Velero: v1.15.2 / Helm Chart: 8.1.0

NAMESPACE=velero
RELEASE_NAME=velero
REGISTRY=harbor.local
CHART_VERSION=8.1.0

helm registry login $REGISTRY

helm upgrade --install $RELEASE_NAME \
  oci://$REGISTRY/helm-chart/velero \
  --version $CHART_VERSION \
  --namespace $NAMESPACE \
  --create-namespace \
  -f values.yaml
