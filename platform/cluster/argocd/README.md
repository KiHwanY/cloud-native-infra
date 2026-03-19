# 🚀 ArgoCD 설치 가이드 (최종본 / Harbor 기반 / Dex 제외)

---

## 📌 1. 구성 기준

- Registry: **harbor.local**
- Ingress: **ingress-nginx + MetalLB (구성 완료)**
- Domain:
    
    👉 `argocd.192.168.2.240.sslip.io`
    

---

## 📁 2. 디렉토리 구조

```
platform/cluster/argocd/
├── helm/
│   ├── install.sh
│   └── values.yaml
├── manifests/
│   ├── 10_ingress_argocd.yaml
│   └── 20_repo_secret.yaml   
└── README.md
```

---

## 🐳 3. Harbor 이미지 준비

### 📌 이미지 규칙

```
harbor.local/library/{서비스명}/{이미지}:{버전}
```

---

### 📌 사용 이미지

```
harbor.local/library/argocd/argocd:v2.11.0
harbor.local/library/redis/redis:7
```

---

### 📌 이미지 업로드

```
# ArgoCD
docker pull quay.io/argoproj/argocd:v2.11.0
docker tag quay.io/argoproj/argocd:v2.11.0 harbor.local/library/argocd/argocd:v2.11.0
docker push harbor.local/library/argocd/argocd:v2.11.0

# Redis
docker pull redis:7
docker tag redis:7 harbor.local/library/redis/redis:7
docker push harbor.local/library/redis/redis:7
```

---

## 📦 4. Helm Chart Harbor 업로드

### 📌 Chart 규칙

```
harbor.local/helm-chart/{차트명}:{버전}
```

---

### 📌 업로드

```
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update

helm pull argo/argo-cd --version 5.51.6
helm push argo-cd-5.51.6.tgz oci://harbor.local/helm-chart
```

---

## ⚙️ 5. values.yaml

```
global:
  image:
    repository: harbor.local/library/argocd/argocd
    tag: v2.11.0

redis:
  image:
    repository: harbor.local/library/redis/redis
    tag: 7

dex:
  enabled: false

server:
  service:
    type: ClusterIP

configs:
  params:
    server.insecure: true
```

---

## 📦 6. 설치 스크립트

`platform/cluster/argocd/helm/install.sh`

```
#!/bin/bash

set -e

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

echo"== 완료 =="
```

---

## 🌐 7. Ingress 설정

`manifests/10_ingress_argocd.yaml`

```
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: argocd
  namespace: argocd
spec:
  ingressClassName: nginx
  rules:
  - host: argocd.192.168.2.240.sslip.io
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: argocd-server
            port:
              number: 80
```

---

## 🚀 8. 설치 실행

```
cd platform/cluster/argocd/helm

chmod +x install.sh
./install.sh

kubectl apply -f ../manifests/
```

---

## 🔑 9. 초기 로그인

```
kubectl -n argocd get secret argocd-initial-admin-secret \
-o jsonpath="{.data.password}" | base64-d
```

---

## 🌍 접속

```
http://argocd.192.168.2.240.sslip.io
```

- ID: `admin`
- PW: 위에서 조회

---

## ✅ 10. 정상 동작 확인

```
kubectl get pods -n argocd
```

👉 전부 `Running` 상태 확인

---

## 🔐 11. GitLab Repository 연동

### 📁 파일 위치

```
platform/cluster/argocd/manifests/20_repo_secret.yaml
```

---

### 📄 repo-secret.yaml

```
apiVersion: v1
kind: Secret
metadata:
  name: repo-data-platform
  namespace: argocd
  labels:
    argocd.argoproj.io/secret-type: repository
type: Opaque
stringData:
  url: http://192.168.2.8:37000/eluna/data-platform.git
  username: <GitLab_ID>
  password: <Personal_Access_Token>
```

---

### 🔑 GitLab 토큰 생성

```
GitLab 접속 → Profile → Preferences → Access Tokens
```

- Scope:
    
    ```
    read_repository
    ```
    

---

### 🚀 적용

```
kubectl apply -f platform/cluster/argocd/manifests/20_repo_secret.yaml
```

---

### 🔍 확인

```
kubectl get secret -n argocd
```

---

---

## 🧪 12. GitOps 테스트 (Portal)

### 📄 portal-app.yaml

```
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: portal
  namespace: argocd
spec:
  project: default

  source:
    repoURL: http://192.168.2.8:37000/eluna/data-platform.git
    targetRevision: main
    path: platform/dashboard/portal/manifests   # 🔥 수정

  destination:
    server: https://kubernetes.default.svc
    namespace: dashboard

  syncPolicy:
    automated:
      prune: true
      selfHeal: true

    syncOptions:
      - CreateNamespace=true
```

---

### 🚀 적용

```
kubectl apply -f portal-app.yaml
```

---

### 🔄 GitOps 동작 확인

1️⃣ Git에서 수정

```
platform/dashboard/portal/manifests/20_configmap_html.yaml
```

---

2️⃣ push

```
git add .
git commit -m "test: portal change"
git push
```

---

3️⃣ 결과

👉 main으로 머지 후 ArgoCD 자동 반영

```
OutOfSync → Synced
```

---

# 🔥 추가 개선 (강추)

👉 install.sh 끝에 이것 추가하면 좋다

```
echo"== argocd manifests 적용 =="
kubectl apply-f ../manifests/
```

👉 이유:

```
Ingress + Repo Secret 자동 적용됨
```

---

# 🎯 최종 구조 (완성형)

```
platform/
└── cluster/
    └── argocd/
        ├── helm/
        └── manifests/
            ├── ingress
            └── repo-secret   👈 Git 연동 핵심
```