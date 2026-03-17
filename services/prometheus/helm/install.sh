#!/bin/bash

NAMESPACE=monitoring
RELEASE_NAME=prometheus
REGISTRY=harbor.local

helm registry login $REGISTRY

helm upgrade --install $RELEASE_NAME \
oci://$REGISTRY/helm-chart/prometheus \
--namespace $NAMESPACE \
--create-namespace \
--version 25.27.0 \
-f values.yaml