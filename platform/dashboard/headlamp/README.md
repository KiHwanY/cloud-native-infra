# Headlamp 설치 가이드 (Harbor + Ingress 자동 인증) - test_260427

---

## 기준 환경

- k8s cluster: **master 1 / worker 5**
- CNI: **Flannel**
- MetalLB: **ingress-nginx에 이미 연동됨**
- Ingress: **ingress-nginx 사용 중**
- Harbor Registry: `harbor.local`

접속 URL

```
http://headlamp.192.168.2.240.sslip.io
```

---

# 1️⃣ 전체 구조

```
external client
      │
      ▼
192.168.2.240 (MetalLB → ingress-nginx)
      │
      ▼
Ingress Controller (nginx)
      │   (Authorization Header 자동 주입)
      ▼
Headlamp Service (ClusterIP)
      │
      ▼
Headlamp Pod
      │
      ▼
Kubernetes API
```

👉 핵심

```
Headlamp = UI only
인증 = ingress-nginx에서 처리
```

---

# 2️⃣ Harbor에 이미지 업로드

## 대상 이미지

```
ghcr.io/headlamp-k8s/headlamp:v0.40.1
```

---

## pull

```
docker pull ghcr.io/headlamp-k8s/headlamp:v0.40.1
```

---

## tag

```
docker tag ghcr.io/headlamp-k8s/headlamp:v0.40.1 \
harbor.local/library/headlamp/headlamp:v0.40.1
```

---

## push

```
docker push harbor.local/library/headlamp/headlamp:v0.40.1
```

---

## 결과

```
harbor.local/library/headlamp/headlamp:v0.40.1
```

---

# 3️⃣ Helm Chart Harbor 업로드

## repo 추가

```
helm repo add headlamp https://kubernetes-sigs.github.io/headlamp/
helm repo update
```

---

## chart 다운로드

```
helm pull headlamp/headlamp --version 0.23.0
```

---

## Harbor 로그인

```
helm registry login harbor.local
```

---

## Harbor push

```
helm push headlamp-0.23.0.tgz oci://harbor.local/helm-chart
```

---

## 결과

```
harbor.local/helm-chart/headlamp
```

---

# 4️⃣ GitOps Repository 구조

```
data-platform
└ platform
   └ dashboard
      └ headlamp
         ├ helm
         │   ├ install.sh
         │   └ values.yaml
         │
         ├ manifests
         │   ├ 10_rbac.yaml
         │   └ 20_ingress.yaml
         │
         └ readme.md
```

---

# 5️⃣ values.yaml

경로

```
platform/dashboard/headlamp/helm/values.yaml
```

내용

```
replicaCount: 1

image:
  repository: harbor.local/library/headlamp/headlamp
  tag: v0.40.1
  pullPolicy: IfNotPresent

service:
  type: ClusterIP# 🔥 중요 (Ingress만 사용)
  port: 80

resources:
  requests:
    cpu: 100m
    memory: 128Mi
  limits:
    cpu: 500m
    memory: 512Mi

serviceAccount:
  create: true
```

---

# 6️⃣ Helm install script

경로

```
platform/dashboard/headlamp/helm/install.sh
```

내용

```
#!/bin/bash

NAMESPACE=headlamp
RELEASE_NAME=headlamp
REGISTRY=harbor.local

helm registry login$REGISTRY

helm upgrade--install$RELEASE_NAME \
oci://$REGISTRY/helm-chart/headlamp \
--namespace$NAMESPACE \
--create-namespace \
-f values.yaml
```

권한

```
chmod +x install.sh
```

---

# 7️⃣ RBAC (Ingress용 토큰 생성)

경로

```
platform/dashboard/headlamp/manifests/10_rbac.yaml
```

```
apiVersion: v1
kind: ServiceAccount
metadata:
  name: headlamp-admin
  namespace: headlamp

---
apiVersion: v1
kind: Secret
metadata:
  name: headlamp-admin-token
  namespace: headlamp
  annotations:
    kubernetes.io/service-account.name: headlamp-admin
type: kubernetes.io/service-account-token

---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: headlamp-admin
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: cluster-admin
subjects:
- kind: ServiceAccount
  name: headlamp-admin
  namespace: headlamp
```

---

# 8️⃣ 토큰 추출

```
kubectl get secret headlamp-admin-token \
-n headlamp \
-ojsonpath="{.data.token}" | base64-d
```

👉 이 값을 아래 Ingress에 넣음

---

# 9️⃣ Ingress (토큰 자동 주입)

경로

```
platform/dashboard/headlamp/manifests/20_ingress.yaml
```

```
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: headlamp
  namespace: headlamp
  annotations:
    nginx.ingress.kubernetes.io/configuration-snippet:|
      proxy_set_header Authorization "Bearer <YOUR_TOKEN>";
spec:
  ingressClassName: nginx
  rules:
  - host: headlamp.192.168.2.240.sslip.io
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: headlamp
            port:
              number: 80
```

---

# 🔟 설치 순서

```
# 1. Helm 배포
cd platform/dashboard/headlamp/helm
./install.sh

# 2. RBAC + Ingress 적용
kubectl apply-f ../manifests

# 3. 확인
kubectl get pods -n headlamp
kubectl get ingress -n headlamp
```

---

# 1️⃣1️⃣ 접속

```
http://headlamp.192.168.2.240.sslip.io
```

---

# 1️⃣2️⃣ 동작 방식

```
사용자 요청
 → ingress-nginx
 → Authorization 헤더 자동 삽입
 → Headlamp
 → Kubernetes API
```

결과

```
로그인 없음
토큰 입력 없음
즉시 접속
```

---
 
# ⚠️ 운영 시 주의사항 (중요)

현재 구조는:

```
cluster-admin 권한 + 무인증 UI
```

👉 반드시 최소 1개 적용 권장

```
- 사내망/VPN 제한
- ingress whitelist
- basic auth 추가
```

---

# 🔥 최종 한줄 정리

```
Headlamp는 UI만 담당
인증은 ingress-nginx가 Bearer Token으로 강제 처리
```