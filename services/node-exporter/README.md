# 📦 Node Exporter 설치 가이드 (Harbor + 내부 수집)

---

## 기준 환경

- k8s cluster: **master 1 / worker 5**
- CNI: **Flannel**
- MetalLB: **ingress-nginx에 이미 연동됨**
- Ingress: **ingress-nginx 사용 중**
- Harbor Registry: `harbor.local`

👉 node-exporter는 외부 접근 없음 (Ingress 미사용)

---

# 1️⃣ 전체 구조

```
각 Node
   │
   ▼
node-exporter (DaemonSet)
   │  (9100 /metrics)
   ▼
Cluster 내부 Service
   │
   ▼
Prometheus (추후 연결)
```

👉 핵심

```
node-exporter = 메트릭 수집 전용
외부 노출 없음
```

---

# 2️⃣ Harbor에 이미지 업로드

## 대상 이미지

```
quay.io/prometheus/node-exporter:v1.8.1
```

---

## pull

```
docker pull quay.io/prometheus/node-exporter:v1.8.1
```

---

## tag

```
docker tag quay.io/prometheus/node-exporter:v1.8.1 \
harbor.local/library/monitoring/node-exporter:v1.8.1
```

---

## push

```
docker push harbor.local/library/monitoring/node-exporter:v1.8.1
```

---

## 결과

```
harbor.local/library/monitoring/node-exporter:v1.8.1
```

---

# 3️⃣ Helm Chart Harbor 업로드

## repo 추가

```
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
```

---

## chart 다운로드

```
helm pull prometheus-community/prometheus-node-exporter --version 4.37.0
```

---

## Harbor 로그인

```
helm registry login harbor.local
```

---

## Harbor push

```
helm push prometheus-node-exporter-4.37.0.tgz \
oci://harbor.local/helm-chart
```

---

## 결과

```
harbor.local/helm-chart/prometheus-node-exporter
```

---

# 4️⃣ GitOps Repository 구조

```
services
└ node-exporter
   ├ helm
   │   ├ install.sh
   │   └ values.yaml
   │
   ├ manifests
   │   └ (사용 안함)
   │
   └ readme.md
```

---

# 5️⃣ values.yaml

경로

```
services/node-exporter/helm/values.yaml
```

내용

```
image:
  repository: harbor.local/library/node-exporter
  tag: v1.8.1
  pullPolicy: IfNotPresent

hostNetwork: true
hostPID: true

tolerations:
  - operator: Exists

service:
  type: ClusterIP
  port: 9100

resources:
  requests:
    cpu: 100m
    memory: 100Mi
  limits:
    cpu: 200m
    memory: 200Mi
```

---

# 6️⃣ Helm install script

경로

```
services/node-exporter/helm/install.sh
```

내용

```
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
```

권한

```
chmod +x install.sh
```

---

# 7️⃣ 설치 순서

```
# 1. Helm 배포
cd services/node-exporter/helm
./install.sh

# 2. 확인
kubectl get pods -n monitoring
kubectl get ds -n monitoring
```

---

# 8️⃣ 정상 설치 여부 확인

---

## Pod 확인

```
kubectl get pods -n monitoring -o wide
```

👉 정상

```
각 노드마다 1개씩 Pod 존재
```

---

## DaemonSet 확인

```
kubectl get ds -n monitoring
```

---

## Service 확인

```
kubectl get svc -n monitoring
```

---

## 메트릭 확인 (로컬 테스트)

```
curl localhost:9100/metrics
```

---

# 9️⃣ 동작 방식

```
각 Node
 → node-exporter
 → /metrics 제공
 → Prometheus가 scrape
```

결과

```
노드 리소스 메트릭 수집 가능
```

---

# ⚠️ 운영 시 주의사항 (중요)

---

## ❗ Ingress 사용 금지

```
node-exporter는 외부 노출 대상 아님
```

---

## ❗ DaemonSet 특성

```
노드 추가 → 자동 생성
노드 삭제 → 자동 제거
```

---

## ❗ master 노드 수집

```
tolerations:
  - operator: Exists
```

---

## ❗ 버전 고정

```
Image: v1.8.1
Chart: 4.37.0
```

---

## ❗ Harbor Pull 문제

```
kubectl describe pod <pod> -n monitoring
```

---

# 🔥 최종 한줄 정리

```
node-exporter는 모든 노드의 메트릭을 수집하는 내부 전용 DaemonSet이며,
외부 노출 없이 Prometheus가 scrape하는 구조로 운영한다.
```