#!/bin/bash

NAMESPACE=monitoring
RELEASE_NAME=prometheus
REGISTRY=harbor.local
CHART_VERSION=82.10.5  # 🔥 명시된 chart 버전

# Harbor 로그인
helm registry login $REGISTRY

# Helm 설치/업그레이드
helm upgrade --install $RELEASE_NAME \
  oci://$REGISTRY/helm-chart/kube-prometheus-stack \
  --version $CHART_VERSION \
  --namespace $NAMESPACE \
  --create-namespace \
  -f values.yaml