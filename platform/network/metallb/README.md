# MetalLB 설치 가이드 

## 1. 개요

MetalLB는 온프레미스 Kubernetes 환경에서 `LoadBalancer` 타입 서비스를 사용할 수 있도록 하는 네트워크 로드밸런서입니다.

본 가이드는 다음 환경을 기준으로 작성되었습니다.

- Kubernetes Cluster
    - Master: 1
    - Worker: 5
- CNI: Flannel
- MetalLB Mode: Layer2
- Master Node IP: 192.168.2.9
- Container Registry: Harbor
- GitOps Repository 기반 설치

---

# 2. GitOps Repository 구조

```
platform/networking/metallb
│
├ helm
│   ├ install.sh
│   └ values.yaml
│
├ manifests
│   ├ 10_ip-pool.yaml
│   └ 20_l2-advert.yaml
│
└ readme.md
```

---

# 3. Harbor Repository 구조

## Container Images

```
harbor.local/library/metallb/controller:v0.15.3
harbor.local/library/metallb/speaker:v0.15.3
```

## Helm Chart (OCI)

```
oci://harbor.local/helm-chart/metallb
```

---

# 4. 사전 준비 (인터넷 환경)

## 4.1 MetalLB 이미지 다운로드

```bash
docker pull quay.io/metallb/controller:v0.15.3
docker pull quay.io/metallb/speaker:v0.15.3
```

---

## 4.2 Harbor 이미지 업로드

```bash
docker tag quay.io/metallb/controller:v0.15.3 harbor.local/library/metallb/controller:v0.15.3
docker tag quay.io/metallb/speaker:v0.15.3 harbor.local/library/metallb/speaker:v0.15.3

docker push harbor.local/library/metallb/controller:v0.15.3
docker push harbor.local/library/metallb/speaker:v0.15.3
```

---

## 4.3 Helm Chart 다운로드

```bash
helm repo add metallb https://metallb.github.io/metallb
helm repo update
helm pull metallb/metallb --version 0.15.3
```

---

## 4.4 Helm Chart Harbor 업로드

```bash
helm registry login harbor.local
helm push metallb-0.15.3.tgz oci://harbor.local/helm-chart
```

---

# 5. Helm 설정

경로

```
platform/networking/metallb/helm/values.yaml
```

설정

```yaml
crds:
  enabled: true

frrk8s:
  enabled: false

controller:
  image:
    repository: harbor.local/library/metallb/controller
    tag: v0.15.3

speaker:
  image:
    repository: harbor.local/library/metallb/speaker
    tag: v0.15.3

  frr:
    enabled: false
```

---

# 6. Helm 설치

경로

```
platform/networking/metallb/helm/install.sh
```

내용

```bash
#!/bin/bash

NAMESPACE=metallb-system
RELEASE_NAME=metallb
REGISTRY=harbor.local

helm registry login $REGISTRY

helm upgrade --install $RELEASE_NAME \
oci://$REGISTRY/helm-chart/metallb \
--namespace $NAMESPACE \
--create-namespace \
-f values.yaml
```

실행

```bash
cd helm
./install.sh
```

---

# 7. IP Pool 설정

MetalLB는 LoadBalancer 서비스에 사용할 IP Pool을 정의해야 합니다.

경로

```
platform/networking/metallb/manifests
```

---

## 7.1 IPAddressPool

파일

```
10_ip-pool.yaml
```

내용

```yaml
apiVersion: metallb.io/v1beta1
kind: IPAddressPool
metadata:
  name: metallb-ip-pool
  namespace: metallb-system
spec:
  addresses:
  - 192.168.2.240-192.168.2.250
```

설명

LoadBalancer 서비스에서 사용할 IP 범위입니다.

---

## 7.2 L2Advertisement

파일

```
20_l2-advert.yaml
```

내용

```yaml
apiVersion: metallb.io/v1beta1
kind: L2Advertisement
metadata:
  name: l2-advert
  namespace: metallb-system
spec:
  ipAddressPools:
  - metallb-ip-pool
```

설명

Layer2 모드에서 MetalLB가 광고할 IP Pool을 지정합니다.

---

# 8. IP Pool 적용

```bash
kubectl apply -f manifests
```

확인

```bash
kubectl get ipaddresspool -n metallb-system
kubectl get l2advertisement -n metallb-system
```

---

# 9. 설치 검증

MetalLB Pod 확인

```bash
kubectl get pods -n metallb-system
```

정상 상태

```
metallb-controller
metallb-speaker
```

---

# 10. LoadBalancer 테스트

예시 서비스

```yaml
apiVersion: v1
kind: Service
metadata:
  name: nginx-test
spec:
  selector:
    app: nginx
  ports:
    - port: 80
  type: LoadBalancer
```

확인

```bash
kubectl get svc
```

예시

```
nginx-test   LoadBalancer   192.168.2.241
```

---

# 11. sslip.io 테스트

MetalLB IP를 이용해 다음과 같이 접근할 수 있습니다.

```
headlamp.192.168.2.241.sslip.io
```

sslip.io는 다음과 같이 자동 매핑됩니다.

```
headlamp.192.168.2.241.sslip.io → 192.168.2.241
```

---

# 12. 운영 시 고려사항

## IP 충돌 방지

MetalLB IP Pool은 DHCP 및 VM IP와 겹치지 않도록 구성해야 합니다.

예시

```
192.168.2.200-230  DHCP
192.168.2.231-239  VM
192.168.2.240-250  MetalLB
```

---

# 13. 다음 단계

MetalLB 설치 이후 다음 플랫폼 컴포넌트를 설치합니다.

1. ingress-nginx
2. headlamp
3. argocd