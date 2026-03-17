#!/bin/bash

NAMESPACE=monitoring
RELEASE_NAME=node-exporter
REGISTRY=harbor.local

helm registry login $REGISTRY

helm upgrade --install $RELEASE_NAME \
oci://$REGISTRY/helm-chart/prometheus-node-exporter \
--namespace $NAMESPACE \
--create-namespace \
--version 4.37.0 \
-f values.yaml