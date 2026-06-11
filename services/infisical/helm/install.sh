#!/bin/bash
NAMESPACE=infisical
RELEASE_NAME=infisical
REGISTRY=harbor.local
CHART_VERSION=1.9.0

helm registry login $REGISTRY

helm upgrade --install $RELEASE_NAME \
  oci://$REGISTRY/helm-chart/infisical-standalone \
  --version $CHART_VERSION \
  --namespace $NAMESPACE \
  --create-namespace \
  -f values.yaml
