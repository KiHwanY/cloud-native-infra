#!/bin/bash

set -euo pipefail

NAMESPACE=argocd
CHART=oci://harbor.local/helm-chart/argo-cd
VERSION=5.51.6

echo "== namespace 생성 =="
kubectl create namespace $NAMESPACE --dry-run=client -o yaml | kubectl apply -f -

echo "== harbor login =="
helm registry login harbor.local

echo "== argocd 설치 =="
helm upgrade --install argocd $CHART \
--version $VERSION \
-n $NAMESPACE \
-f values.yaml

echo "== 완료 =="