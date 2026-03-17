# ingress-nginx 설치 가이드 (v1.14.3) 

기준 환경:

- k8s cluster: **master 1 / worker 5**
- CNI: **Flannel**
- MetalLB mode: **Layer2**
- master IP: **192.168.2.9**
- Harbor
    - 이미지: `harbor.local/library/...`
    - Helm chart: `harbor.local/helm-chart/...`
- GitOps repo

```
data-platform/platform/networking/ingress-nginx
```

---

# 1️⃣ GitOps Repository 구조

```
data-platform
└ platform
   └ networking
      └ ingress-nginx
         ├ helm
         │   ├ install.sh
         │   └ values.yaml
         │
         ├ manifests
         │   └ 10_ingressclass.yaml
         │
         └ readme.md
```

---

# 2️⃣ 인터넷 환경에서 준비 (이미지 → Harbor)

ingress-nginx **1.14.3 기준**

필요 이미지

```
registry.k8s.io/ingress-nginx/controller:v1.14.3
registry.k8s.io/ingress-nginx/kube-webhook-certgen:v1.5.2
```

---

## image pull

```
docker pull registry.k8s.io/ingress-nginx/controller:v1.14.3
docker pull registry.k8s.io/ingress-nginx/kube-webhook-certgen:v1.5.2
```

---

## image tag

```
docker tag registry.k8s.io/ingress-nginx/controller:v1.14.3 \
harbor.local/library/ingress-nginx/controller:v1.14.3

docker tag registry.k8s.io/ingress-nginx/kube-webhook-certgen:v1.5.2 \
harbor.local/library/ingress-nginx/kube-webhook-certgen:v1.5.2
```

---

## image push

```
docker push harbor.local/library/ingress-nginx/controller:v1.14.3

docker push harbor.local/library/ingress-nginx/kube-webhook-certgen:v1.5.2
```

---

# 3️⃣ Helm Chart Harbor OCI 업로드

Helm repo 추가

```
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update
```

---

chart 다운로드

```
helm pull ingress-nginx/ingress-nginx --version 4.14.0
```

---

Harbor login

```
helm registry login harbor.local
```

---

Harbor push

```
helm push ingress-nginx-4.14.0.tgz oci://harbor.local/helm-chart
```

결과

```
harbor.local/helm-chart/ingress-nginx
```

---

# 4️⃣ values.yaml 작성

경로

```
platform/networking/ingress-nginx/helm/values.yaml
```

내용

```
controller:

  replicaCount: 2

  ingressClassResource:
    name: nginx
    enabled: true
    default: true

  service:
    type: LoadBalancer

  image:
    registry: harbor.local
    image: library/ingress-nginx/controller
    tag: v1.14.3

  admissionWebhooks:
    patch:
      image:
        registry: harbor.local
        image: library/ingress-nginx/kube-webhook-certgen
        tag: v1.5.2

  metrics:
    enabled: true
```

---

설명

| 항목 | 설명 |
| --- | --- |
| replicaCount | ingress controller replica |
| service.type | MetalLB LoadBalancer |
| controller.image | Harbor controller 이미지 |
| admissionWebhooks.patch.image | webhook 이미지 |
| ingressClassResource | ingress class 자동 생성 |

---

# 5️⃣ Helm install script

경로

```
platform/networking/ingress-nginx/helm/install.sh
```

내용

```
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
```

권한

```
chmod +x install.sh
```

---

# 6️⃣ IngressClass 생성

경로

```
platform/networking/ingress-nginx/manifests
```

---

## 10_ingressclass.yaml

```
apiVersion: networking.k8s.io/v1
kind: IngressClass
metadata:
  name: nginx
spec:
  controller: k8s.io/ingress-nginx
```

---

# 7️⃣ 설치 순서

Helm 설치

```
cd helm
./install.sh
```

확인

```
kubectl get pods -n ingress-nginx
```

정상

```
ingress-nginx-controller
```

---

IngressClass 적용

```
kubectl apply -f ../manifests
```

확인

```
kubectl get ingressclass
```

예시

```
NAME    CONTROLLER
nginx   k8s.io/ingress-nginx
```

---

# 8️⃣ MetalLB 연동 확인

서비스 확인

```
kubectl get svc -n ingress-nginx
```

예시

```
ingress-nginx-controller   LoadBalancer   192.168.2.241
```

설명

```
MetalLB가 ingress controller에 VIP 할당
```

---

# 9️⃣ 테스트 Ingress

테스트 앱

```
kubectl create deployment nginx --image=nginx
kubectl expose deployment nginx --port 80
```

---

Ingress

```
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: nginx-test
spec:
  ingressClassName: nginx
  rules:
  - host: nginx.local
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: nginx
            port:
              number: 80
```

---

# 🔟 접속 테스트

hosts

```
192.168.2.241 nginx.local
```

접속

```
http://nginx.local
```

정상

```
NGINX welcome page
```