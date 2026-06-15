# cert-manager

## 개요

cert-manager는 Kubernetes 환경에서 TLS 인증서 발급 및 관리를 자동화하기 위한 오픈소스이다.

본 구성은 ELUNA 개발환경 기준으로 작성되었으며, 향후 KT DS 폐쇄망 환경 이관을 고려하여 Harbor Registry 및 Harbor OCI Helm Chart Repository를 사용한다.

---

## 버전 정보

| 항목           | 버전      |
| ------------ | ------- |
| cert-manager | v1.18.2 |
| Helm Chart   | v1.18.2 |

---

## 이미지 목록

| 이미지                                                       |
| --------------------------------------------------------- |
| harbor.local/library/cert-manager-controller:v1.18.2      |
| harbor.local/library/cert-manager-webhook:v1.18.2         |
| harbor.local/library/cert-manager-cainjector:v1.18.2      |
| harbor.local/library/cert-manager-startupapicheck:v1.18.2 |
| harbor.local/library/cert-manager-acmesolver:v1.18.2      |

---

## Helm Chart

Repository

oci://harbor.local/helm-chart/cert-manager

---

## 설치 전 확인사항

### Harbor 이미지 확인

```bash
kubectl run test --rm -it \
--image=harbor.local/library/cert-manager-controller:v1.18.2 \
--restart=Never
```

### Helm Chart 확인

```bash
helm show chart oci://harbor.local/helm-chart/cert-manager --version v1.18.2
```

---

## 설치

```bash
chmod +x install.sh
./install.sh
```

---

## 설치 확인

### Pod 상태 확인

```bash
kubectl get pods -n cert-manager
```

예상 결과

```text
cert-manager
cert-manager-webhook
cert-manager-cainjector
```

모두 Running 상태

---

### CRD 확인

```bash
kubectl get crd | grep cert-manager.io
```

예상 결과

```text
certificates.cert-manager.io
clusterissuers.cert-manager.io
issuers.cert-manager.io
certificaterequests.cert-manager.io
orders.acme.cert-manager.io
challenges.acme.cert-manager.io
```

---

## 제거

```bash
chmod +x uninstall.sh
./uninstall.sh
```

참고:

crds.keep=true 설정으로 인해 CRD는 삭제되지 않는다.

---

## 향후 활용

* Ingress TLS 인증서 관리
* OpenLDAP + Authelia 인증 환경
* Grafana HTTPS 적용
* Airflow HTTPS 적용
* AKHQ HTTPS 적용

---

## 관련 OSS 의존성

선행 OSS

* ingress-nginx

후행 OSS

* OpenLDAP
* Authelia
* Grafana
* Airflow
* AKHQ
