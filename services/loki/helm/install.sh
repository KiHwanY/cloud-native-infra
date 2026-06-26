#!/bin/bash

NAMESPACE=monitoring
RELEASE_NAME=loki
REGISTRY=harbor.local
CHART_VERSION=6.6.4  # Loki Helm chart version

# Harbor 로그인
helm registry login $REGISTRY

# Helm 설치/업그레이드
helm upgrade --install $RELEASE_NAME \
  oci://$REGISTRY/helm-chart/loki \
  --version $CHART_VERSION \
  --namespace $NAMESPACE \
  --create-namespace \
  -f values.yaml
