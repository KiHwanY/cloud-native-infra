#!/bin/bash
NAMESPACE=infisical
RELEASE_NAME=secrets-operator
REGISTRY=harbor.local
CHART_VERSION=0.11.0

helm registry login $REGISTRY

helm upgrade --install $RELEASE_NAME \
  oci://$REGISTRY/helm-chart/secrets-operator \
  --version $CHART_VERSION \
  --namespace $NAMESPACE \
  --create-namespace \
  -f values.yaml
