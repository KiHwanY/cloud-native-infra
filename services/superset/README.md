# Superset 운영형 구축 가이드

## 1. 개요

Superset은 데이터 시각화 및 대시보드 구성을 위한 오픈소스 BI 플랫폼입니다.

본 가이드는 Helm 기반으로 Superset을 배포하되, 운영 환경에 맞게 Harbor에 등록된 커스텀 이미지와 Harbor OCI Helm Chart를 사용하는 방식으로 구성한 내용을 정리한 문서입니다.

적용 기준은 다음과 같습니다.

* Superset 커스텀 이미지 사용
* PostgreSQL / Redis Harbor 이미지 사용
* Superset Helm Chart Harbor OCI 저장소 사용
* `bootstrapScript` 제거
* Superset Secret Key와 PostgreSQL 비밀번호를 Infisical로 관리

기존 Helm 배포 방식에서는 Pod 시작 시 `bootstrapScript`를 통해 `psycopg2-binary`, `trino` 패키지를 매번 설치하는 구조였으며, 운영 환경에서는 다음과 같은 문제가 있었습니다.

* 재기동 시 기동 속도가 느림
* 외부 패키지 다운로드에 의존함
* 운영 환경에서 일관성 있는 배포가 어려움

따라서 본 가이드에서는 필요한 패키지가 포함된 Superset 커스텀 이미지를 Harbor에서 사용하고, Helm `values.yaml`에서 해당 이미지를 참조하는 운영형 구성을 기준으로 설명합니다.

---

# 2. GitOps Repository 구조

```text
platform/monitoring/superset
├─ yaml
│  └─ 10_superset_namespace.yaml
├─ helm
│  └─ 20_superset_values.yaml
└─ readme.md
```

설명

* `yaml/10_superset_namespace.yaml` : Superset 네임스페이스 생성용 YAML
* `helm/20_superset_values.yaml` : Superset 운영 배포용 Helm values 파일
* `readme.md` : 설치 및 운영 가이드 문서

---

# 3. Harbor Repository 구조

## Container Images

```text
harbor.local/library/superset-custom:5.0.1
harbor.local/library/postgresql:16
harbor.local/library/redis:7.2
```

## Helm Chart (OCI)

```text
oci://harbor.local/helm-chart/superset
```

---

# 4. Helm 설정

경로

```text
data-platform/services/superset/helm/10_superset_values.yaml
```

설정

```yaml
service:
  type: NodePort
  nodePort:
    http: 32088

ingress:
  enabled: false

image:
  repository: harbor.local/library/superset-custom
  tag: "5.0.1"
  pullPolicy: IfNotPresent

initImage:
  repository: harbor.local/library/superset-dockerize
  tag: "dockerize"
  pullPolicy: IfNotPresent

postgresql:
  enabled: true
  image:
    registry: harbor.local
    repository: library/postgresql
    tag: "16"
  auth:
    username: admin
    existingSecret: superset-postgresql-infisical
    secretKeys:
      adminPasswordKey: postgres-password
      userPasswordKey: password
    database: superset
  primary:
    persistence:
      enabled: true
      storageClass: rook-ceph-block
      size: 8Gi

redis:
  enabled: true
  image:
    registry: harbor.local
    repository: library/redis
    tag: "7.2"

supersetNode:
  replicaCount: 1

supersetWorker:
  replicaCount: 1

supersetCeleryBeat:
  enabled: true

secretEnv:
  create: false

envFromSecret: superset-env-infisical

configOverrides:
  secret_from_env: |
    SECRET_KEY = os.environ["SUPERSET_SECRET_KEY"]

init:
  createAdmin: false

```

---

# 5. Helm 설치

Harbor OCI 저장소에 등록된 Superset Helm Chart를 기준으로 배포합니다.

```bash
helm registry login harbor.local

helm upgrade --install superset oci://harbor.local/helm-chart/superset \
  --version 0.15.2 \
  -n superset \
  --create-namespace \
  -f 20_superset_values.yaml \
  --timeout 10m
```

설치 후 확인

```bash
helm list -n superset
kubectl get pods -n superset
```

설명

* `helm registry login` : Harbor OCI 레지스트리 로그인
* `oci://harbor.local/helm-chart/superset` : Harbor에 등록된 Superset Helm Chart 경로
* `helm upgrade --install` : 기존 릴리스가 있으면 업그레이드, 없으면 신규 설치
* `--create-namespace` : `superset` 네임스페이스가 없으면 생성
* `-f 20_superset_values.yaml` : 운영용 values 설정 적용

---

# 6. Helm 템플릿 렌더링 확인

배포 전에 템플릿 에러가 없는지 먼저 확인합니다.

```bash
helm template superset oci://harbor.local/helm-chart/superset \
  --version 0.15.2 \
  -n superset \
  -f 20_superset_values.yaml > /tmp/superset-rendered.yaml
```

렌더링 에러가 없으면 실제 배포를 진행합니다.

---

# 7. 배포 상태 확인

## Pod 확인

```bash
kubectl get pods -n superset -w
```

## Helm 릴리스 확인

```bash
helm list -n superset
```

## Service 확인

```bash
kubectl get svc -n superset
```

## 실제 적용 이미지 확인

```bash
kubectl get pod -n superset <superset-pod명> -o jsonpath='{.spec.containers[*].image}'
echo
```

---

# 8. 정상 동작 기준

정상 배포 시 아래와 같이 확인됩니다.

* `superset-postgresql-0` → `1/1 Running`
* `superset-redis-master-0` → `1/1 Running`
* `superset-init-db-*` → `Completed`
* `superset-*` → `1/1 Running`
* `superset-worker-*` → `1/1 Running`
* `superset-celerybeat-*` → `1/1 Running`

---

# 9. 접속 확인

서비스가 `NodePort 32088`으로 구성되어 있으므로 아래 주소로 접속합니다.

```text
http://<노드IP>:32088
```

기본 관리자 계정

```text
ID: admin
PW: admin
```

---

# 10. 운영 시 고려사항

## bootstrapScript 제거

운영 환경에서는 Pod 시작 시마다 `pip install` 하지 않고, 필요한 패키지를 포함한 커스텀 이미지를 사용합니다.

## Harbor 이미지 사용

외부 이미지 pull 의존성을 줄이기 위해 Superset, PostgreSQL, Redis 이미지를 Harbor 기준으로 맞춥니다.

## PostgreSQL PVC 설정

PostgreSQL PVC가 `Pending` 되지 않도록 `storageClass`를 명시해야 합니다.

예시

```yaml
primary:
  persistence:
    enabled: true
    storageClass: rook-ceph-block
    size: 8Gi
```

## DB 접속정보 관리

Infisical Operator가 생성한 `superset-env-infisical` Secret을 환경변수로 주입하여
Superset의 DB 접속 정보를 구성합니다. PostgreSQL도 별도의
`superset-postgresql-infisical` Secret에서 동일한 비밀번호를 참조합니다.

## Harbor 인증서 문제

사설 인증서 환경에서는 아래와 같은 오류가 발생할 수 있습니다.

```text
x509: certificate signed by unknown authority
```

## Harbor 프로젝트명 확인

Harbor 프로젝트가 `library`가 아닌 경우 실제 프로젝트명에 맞게 이미지 경로를 수정해야 합니다.

---

# 11. 운영 적용 후 기대 효과

## 재기동 속도 개선

Pod 시작 시 `pip install`을 수행하지 않으므로 기동 시간이 단축됩니다.

## 외부 의존성 제거

외부 패키지 다운로드 의존을 줄여 운영 안정성을 높일 수 있습니다.

## 배포 일관성 확보

이미지 내부에 필요한 패키지가 포함되어 있으므로 환경마다 다른 동작이 발생할 가능성을 줄일 수 있습니다.

## 설정 명확화

Superset과 PostgreSQL이 Infisical의 동일한 DB 비밀번호를 참조하므로
Git에 평문 비밀번호를 남기지 않으면서 인증 mismatch를 예방할 수 있습니다.

---

# 12. 다음 단계

Superset 설치 이후 다음 작업을 진행할 수 있습니다.

1. Trino 데이터베이스 연결
2. Ceph / Delta Lake 데이터 조회 검증
3. 대시보드 및 차트 구성
4. 운영 계정 및 권한 정책 정리

