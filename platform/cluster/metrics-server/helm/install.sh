#!/bin/bash

NAMESPACE=kube-system
RELEASE_NAME=metrics-server
REGISTRY=harbor.local

helm registry login $REGISTRY

helm upgrade --install $RELEASE_NAME \
oci://$REGISTRY/helm-chart/metrics-server \
--namespace $NAMESPACE \
--create-namespace \
-f values.yaml