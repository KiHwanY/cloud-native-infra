#!/bin/bash
NAMESPACE=keda
RELEASE_NAME=keda
REGISTRY=harbor.local
CHART_VERSION=2.19.0

helm registry login $REGISTRY

helm upgrade --install $RELEASE_NAME \
  oci://$REGISTRY/helm-chart/keda \
  --version $CHART_VERSION \
  --namespace $NAMESPACE \
  --create-namespace \
  -f values.yaml
