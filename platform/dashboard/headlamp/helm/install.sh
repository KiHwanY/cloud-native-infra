#!/bin/bash

NAMESPACE=headlamp
RELEASE_NAME=headlamp
REGISTRY=harbor.local

helm registry login $REGISTRY

helm upgrade --install $RELEASE_NAME \
oci://$REGISTRY/helm-chart/headlamp \
--namespace $NAMESPACE \
--create-namespace \
-f values.yaml