# Metrics-Server 설치 가이드 (Harbor 기반, GitOps) 

기준 환경

- k8s cluster: **master 1 / worker 5**
- CNI: **Flannel**
- MetalLB mode: **Layer2**
- master IP: **192.168.2.9**
- MetalLB external IP: **192.168.2.240**
- Harbor
    - 이미지: `harbor.local/library/...`
    - Helm chart: `harbor.local/helm-chart/...`

GitOps repo

```
data-platform/platform/cluster/metrics-server
```

---

# 1️⃣ GitOps Repository 구조

```
data-platform
└ platform
   └ cluster
      └ metrics-server
         ├ helm
         │   ├ install.sh
         │   └ values.yaml
         │
         ├ manifests
         │   └ 10_rbac.yaml
         │
         └ readme.md
```

---

# 2️⃣ 기존 설치 삭제 (선택 사항)

기존 Helm 설치 혹은 kube-system에 설치된 metrics-server가 있다면 삭제:

```
kubectl delete deployment metrics-server -n kube-system
kubectl delete service metrics-server -n kube-system
kubectl delete clusterrolebinding metrics-server:system:auth-delegator
kubectl delete clusterrole system:metrics-server
kubectl delete serviceaccount metrics-server -n kube-system
```

---

# 3️⃣ 인터넷 환경에서 이미지 → Harbor

metrics-server 이미지

```
registry.k8s.io/metrics-server/metrics-server:v0.8.0
```

---

## image pull

```
docker pull registry.k8s.io/metrics-server/metrics-server:v0.8.0
```

---

## image tag

```
docker tag registry.k8s.io/metrics-server/metrics-server:v0.8.0 \
harbor.local/library/kube-system/metrics-server:v0.8.0
```

---

## image push

```
docker push harbor.local/library/kube-system/metrics-server:v0.8.0
```

결과

```
harbor.local/library/kube-system/metrics-server:v0.8.0
```

---

# 4️⃣ Helm Chart Harbor OCI 업로드

Helm repo 추가

```
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/
helm repo update
```

---

chart 다운로드

```
helm pull metrics-server/metrics-server--version3.13.0
```

---

Harbor login

```
helm registry login harbor.local
```

---

Harbor push

```
helm push metrics-server-3.13.0.tgz oci://harbor.local/helm-chart
```

결과

```
harbor.local/helm-chart/metrics-server
```

---

# 5️⃣ values.yaml 작성

경로

```
platform/monitoring/metrics-server/helm/values.yaml
```

내용

```
replicaCount: 1

args:
  - --kubelet-insecure-tls
  - --kubelet-preferred-address-types=InternalIP,Hostname,ExternalIP

image:
  repository: harbor.local/library/kube-system/metrics-server
  tag: v0.8.0
  pullPolicy: IfNotPresent

resources:
  requests:
    cpu: 100m
    memory: 128Mi
  limits:
    cpu: 500m
    memory: 512Mi
```

---

# 6️⃣ Helm install script

경로

```
platform/cluster/metrics-server/helm/install.sh
```

내용

```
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
```

권한

```
chmod +x install.sh
```

---

# 7️⃣ RBAC (기본 ClusterRole 필요)

경로

```
platform/monitoring/metrics-server/manifests/10_rbac.yaml
```

내용

```
apiVersion: v1
kind: ServiceAccount
metadata:
  name: metrics-server
  namespace: kube-system

---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: system:metrics-server
rules:
- apiGroups: [""]
  resources:
  - pods
  - nodes
  - nodes/stats
  - namespaces
  verbs: ["get","list","watch"]
- apiGroups: ["metrics.k8s.io"]
  resources: ["*"]
  verbs: ["get","list","watch"]

---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: metrics-server:system:auth-delegator
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: system:metrics-server
subjects:
- kind: ServiceAccount
  name: metrics-server
  namespace: kube-system
```

---

# 8️⃣ 설치 순서

Helm 설치

```
cd helm
./install.sh
```

확인

```
kubectl get pods -n kube-system |grep metrics-server
kubectl top nodes
kubectl top pods --all-namespaces
```