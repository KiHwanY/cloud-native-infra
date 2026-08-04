# SonarQube Community Build

이 디렉터리는 SonarQube Community Build와 전용 PostgreSQL을 Kubernetes에 배포한다.
소스 코드 분석기는 CI 또는 개발 환경에서 실행하고, SonarQube 서버는 분석 결과와
품질 게이트를 관리한다.

## 구성

- SonarQube Helm chart: `sonarqube:2026.4.0`
- SonarQube image: `harbor.local/library/sonarqube/sonarqube:26.7.0.124771-community`
- PostgreSQL image: `harbor.local/library/postgresql:16` (PostgreSQL 16.1, Bitnami)
- Namespace: `sonarqube`
- SonarQube data: Ceph RBD 30Gi
- PostgreSQL data: Ceph RBD 20Gi
- Service: ClusterIP 9000
- Ingress: `https://sonarqube.192.168.2.240.sslip.io`
- Monitoring: Prometheus PodMonitor
- Standby replicas: SonarQube 0 / PostgreSQL 0

현재는 구축 및 연동 검증을 완료한 뒤 자원 절약을 위해 두 워크로드를 정지한 대기 상태다.
Ingress, Secret, Service와 Ceph PVC는 유지되므로 데이터 손실 없이 다시 기동할 수 있다.

재기동할 때는 아래 두 값을 `1`로 변경하고 Git에 반영한다.

- `helm/values.yaml`: `replicaCount: 1`
- `manifests/10_postgresql/20_statefulset.yaml`: `spec.replicas: 1`

## 배포 전 Infisical 설정

Infisical 프로젝트 `data-platform-qq-yi`, 환경 `dev`, 경로 `/SonarQube`에 다음 값을 만든다.

- `SONARQUBE_DB_ADMIN_PASSWORD`: PostgreSQL 관리자 비밀번호
- `SONARQUBE_DB_PASSWORD`: SonarQube 전용 DB 사용자 비밀번호
- `SONARQUBE_MONITORING_PASSCODE`: 상태 확인 및 모니터링 API용 passcode

세 값 모두 길고 서로 다른 임의 문자열을 사용한다. Git에는 평문 비밀번호를 저장하지 않는다.

## Harbor 준비

SonarQube 이미지를 내부 Harbor로 미러링한다.

```powershell
Set-Location services/sonarqube
.\mirror-image.ps1
```

공식 Helm chart도 내부 Harbor OCI 저장소에 올린다.

```powershell
helm repo add sonarqube https://SonarSource.github.io/helm-chart-sonarqube
helm repo update
helm pull sonarqube/sonarqube --version 2026.4.0

$repoRoot = (git rev-parse --show-toplevel).Trim()
$caManifest = Join-Path $repoRoot "bootstrap/03_argocd/manifests/50_argocd_tls_certs_cm.yaml"
$harborCa = Join-Path $env:TEMP "harbor-root-ca.crt"
$manifestContents = Get-Content $caManifest -Raw -Encoding UTF8
$caContents = [regex]::Match(
  $manifestContents,
  '(?ms)^\s+-----BEGIN CERTIFICATE-----.*?^\s+-----END CERTIFICATE-----'
).Value -replace '(?m)^\s+', ''

if ([string]::IsNullOrWhiteSpace($caContents)) {
  throw "Harbor CA certificate was not found in $caManifest"
}

[System.IO.File]::WriteAllText(
  $harborCa,
  $caContents + [Environment]::NewLine,
  [System.Text.Encoding]::ASCII
)

helm registry login harbor.local --ca-file $harborCa
helm push .\sonarqube-2026.4.0.tgz oci://harbor.local/helm-chart `
  --ca-file $harborCa
```

## 배포 순서

Argo CD가 아래 순서로 자동 동기화한다.

1. `sonarqube-namespace`
2. `sonarqube-secrets`
3. `sonarqube-postgresql`
4. `sonarqube-helm`
5. `sonarqube-ingress`

## 확인

```powershell
kubectl -n sonarqube get infisicalsecret,secret,pod,service,pvc
kubectl -n sonarqube rollout status statefulset/sonarqube-postgresql --timeout=5m
kubectl -n sonarqube rollout status deployment/sonarqube-sonarqube --timeout=15m
kubectl -n sonarqube get ingress sonarqube
```

상태 API를 확인한다.

```powershell
Invoke-RestMethod https://sonarqube.192.168.2.240.sslip.io/api/system/status
```

최초 로그인 계정은 `admin` / `admin`이며 즉시 비밀번호 변경이 요구된다.

## 주의

- 현재 클러스터 Kubernetes 1.30은 SonarQube Community Build의 공식 지원 범위 밖이다.
  Helm chart 자체는 Kubernetes 1.24 이상을 허용하므로 기술적 배포와 검증은 가능하지만,
  운영 전 Kubernetes 업그레이드가 필요하다.
- SonarQube는 내장 Elasticsearch 때문에 `vm.max_map_count=524288` 등의 커널 설정이 필요하다.
  공식 chart의 privileged `initSysctl` 컨테이너가 이를 적용한다.
- PostgreSQL PVC는 StatefulSet 삭제 또는 축소 시에도 `Retain`한다.
