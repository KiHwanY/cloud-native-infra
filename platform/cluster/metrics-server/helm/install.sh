#!/bin/bash

NAMESPACE=kube-system
RELEASE_NAME=metrics-server
REGISTRY=harbor.local

# Deployment / Service / SA / RoleBinding / ClusterRole / ClusterRoleBinding
kubectl delete deployment metrics-server -n $NAMESPACE --ignore-not-found
kubectl delete service metrics-server -n $NAMESPACE --ignore-not-found
kubectl delete serviceaccount metrics-server -n $NAMESPACE --ignore-not-found
kubectl delete rolebinding metrics-server-auth-reader -n $NAMESPACE --ignore-not-found
kubectl delete clusterrole system:metrics-server --ignore-not-found
kubectl delete clusterrolebinding system:metrics-server --ignore-not-found
kubectl delete clusterrolebinding metrics-server:system:auth-delegator --ignore-not-found

# APIService
kubectl delete apiservice v1beta1.metrics.k8s.io --ignore-not-found

# Helm 로그인
helm registry login $REGISTRY

# Helm 설치
helm upgrade --install $RELEASE_NAME \
oci://$REGISTRY/helm-chart/metrics-server \
--namespace $NAMESPACE \
-f values.yaml