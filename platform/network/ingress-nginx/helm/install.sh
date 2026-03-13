#!/bin/bash

NAMESPACE=ingress-nginx
RELEASE_NAME=ingress-nginx
REGISTRY=harbor.local

helm registry login $REGISTRY

helm upgrade --install $RELEASE_NAME \
oci://$REGISTRY/helm-chart/ingress-nginx \
--namespace $NAMESPACE \
--create-namespace \
-f values.yaml