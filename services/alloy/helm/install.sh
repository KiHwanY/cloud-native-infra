#!/bin/bash

NAMESPACE=monitoring
RELEASE_NAME=alloy
REGISTRY=harbor.local
CHART_VERSION=0.1.1

# Harbor 로그인
helm registry login $REGISTRY

# Helm 설치/업그레이드
helm upgrade --install $RELEASE_NAME \
  oci://$REGISTRY/helm-chart/alloy \
  --version $CHART_VERSION \
  --namespace $NAMESPACE \
  --create-namespace \
  -f values.yaml
