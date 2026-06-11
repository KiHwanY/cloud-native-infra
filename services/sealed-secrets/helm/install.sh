#!/bin/bash
NAMESPACE=sealed-secrets
RELEASE_NAME=sealed-secrets
REGISTRY=harbor.local
CHART_VERSION=2.17.2

helm registry login $REGISTRY

helm upgrade --install $RELEASE_NAME \
  oci://$REGISTRY/helm-chart/sealed-secrets \
  --version $CHART_VERSION \
  --namespace $NAMESPACE \
  --create-namespace \
  -f values.yaml
