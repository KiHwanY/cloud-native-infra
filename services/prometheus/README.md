# 🟢 Kubernetes 모니터링 배포 가이드

**(kube-prometheus-stack 기반, Harbor + Ingress + GitOps)**

---

## 0️⃣ 기준 환경

- k8s cluster: **master 1 / worker 5**
- CNI: **Flannel**
- MetalLB: **192.168.2.240** (Ingress 외부 IP)
- Ingress: **ingress-nginx**
- Harbor Registry: `harbor.local`

접속 URL:

```
Prometheus: http://prometheus.192.168.2.240.sslip.io
Grafana:    http://grafana.192.168.2.240.sslip.io
```

---

## 1️⃣ GitOps Repository 구조

```
platform/monitoring/kube-prometheus
├ helm
│  ├ install.sh
│  └ values.yaml
├ manifests
│  ├ 10_ingress_prometheus.yaml
│  └ 20_ingress_grafana.yaml
└ README.md
```

---

## 2️⃣ Helm values.yaml (Harbor + PVC + 이미지 버전 명시)

경로: `platform/monitoring/kube-prometheus/helm/values.yaml`

```
# ======================================
# NodeExporter + Prometheus + Grafana
# ======================================

# NodeExporter
nodeExporter:
  enabled: true
  image:
    registry: harbor.local
    repository: library/monitoring/node-exporter
    tag: v1.8.1
    pullPolicy: IfNotPresent

# Prometheus 서버
prometheus:
  service:
    type: ClusterIP
    port: 80# Ingress 연동용
    targetPort: 9090# 실제 pod 포트
  prometheusSpec:
    storageSpec:
      volumeClaimTemplate:
        spec:
          storageClassName: rook-ceph-block
          accessModes: ["ReadWriteOnce"]
          resources:
            requests:
              storage: 20Gi
    image:
      registry: harbor.local
      repository: library/monitoring/prometheus
      tag: v2.50.0
      pullPolicy: IfNotPresent

# Alertmanager
alertmanager:
  alertmanagerSpec:
    storage:
      volumeClaimTemplate:
        spec:
          storageClassName: rook-ceph-block
          accessModes: ["ReadWriteOnce"]
          resources:
            requests:
              storage: 5Gi
    image:
      registry: harbor.local
      repository: library/monitoring/alertmanager
      tag: v0.26.0
      pullPolicy: IfNotPresent

# Grafana
grafana:
  image:
    registry: harbor.local
    repository: library/monitoring/grafana
    tag: 12.4.0
    pullPolicy: IfNotPresent

# RBAC
rbac:
  create: true
```

---

## 3️⃣ Helm 설치 스크립트

경로: `platform/monitoring/kube-prometheus/helm/install.sh`

```
#!/bin/bash

NAMESPACE=monitoring
RELEASE_NAME=kube-prometheus
REGISTRY=harbor.local
CHART_VERSION=82.10.5# kube-prometheus-stack chart 최신버전

# Harbor 로그인
helm registry login$REGISTRY

# Helm 설치/업그레이드
helm upgrade--install$RELEASE_NAME \
  oci://$REGISTRY/helm-chart/kube-prometheus-stack \
--version$CHART_VERSION \
--namespace$NAMESPACE \
--create-namespace \
-f values.yaml
```

권한 부여:

```
chmod+x install.sh
```

---

## 4️⃣ Ingress manifests

### Prometheus

경로: `manifests/10_ingress_prometheus.yaml`

```
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: prometheus
  namespace: monitoring
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  ingressClassName: nginx
  rules:
  - host: prometheus.192.168.2.240.sslip.io
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: prometheus-kube-prometheus-prometheus
            port:
              number: 80
```

### Grafana

경로: `manifests/20_ingress_grafana.yaml`

```
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: grafana
  namespace: monitoring
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  ingressClassName: nginx
  rules:
  - host: grafana.192.168.2.240.sslip.io
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: prometheus-grafana
            port:
              number: 80
```

---

## 5️⃣ 설치 순서

```
# 1. Helm 배포
cd platform/monitoring/kube-prometheus/helm
./install.sh

# 2. Ingress 적용
kubectl apply-f ../manifests

# 3. 상태 확인
kubectl get pods-n monitoring
kubectl get svc-n monitoring
kubectl get ingress-n monitoring
```

- Prometheus: `http://prometheus.192.168.2.240.sslip.io`
- Grafana: `http://grafana.192.168.2.240.sslip.io`
- Grafana 기본 계정: `admin / prom-operator` (values.yaml에서 변경 가능)

---

## 6️⃣ 주의사항

1. NodeExporter는 **이미 Harbor에서 가져오도록 image 설정 필수**
2. Prometheus와 Alertmanager PVC는 Ceph 사용 → `rook-ceph-block`
3. Ingress host와 service port 정확히 매칭 필요 (503 방지)
4. 기존 node-exporter나 Prometheus Pod가 있으면 **삭제 후 재배포**
5. 외부 접근 시 Basic Auth 또는 Bearer Token 적용 가능