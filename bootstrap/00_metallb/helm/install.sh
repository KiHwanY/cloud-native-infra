#!/bin/bash

# [BOOTSTRAP ONLY]

NAMESPACE=metallb-system
RELEASE_NAME=metallb
REGISTRY=harbor.local

helm registry login $REGISTRY

helm upgrade --install $RELEASE_NAME \
oci://$REGISTRY/helm-chart/metallb \
--namespace $NAMESPACE \
--create-namespace \
-f values.yaml