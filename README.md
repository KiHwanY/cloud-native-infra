# abcd
# Kubernetes Data Platform Repository

본 저장소는 ELUNA 데이터플랫폼 Kubernetes 리소스를  
형상관리하기 위한 공식 Git 저장소입니다.

현재 단계에서는 YAML 파일을 Git 기반으로 관리하는 것을 목적에 두며,  
향후 **Argo CD 기반 GitOps 체계**로 확장 가능한 구조를 기준으로 설계되었습니다.

---

# 📌 운영 원칙

1. 모든 Kubernetes 리소스는 본 저장소에 등록한다.
2. 클러스터 반영 전 Git 커밋을 선행한다.
3. 변경은 Pull Request 기반으로 관리한다.
4. 서비스 단위로 디렉터리를 구분한다.
5. Helm과 Raw YAML을 혼합하여 관리할 수 있다.
6. Git 저장소를 Single Source of Truth로 관리한다.
7. Helm 설치 시 필요한 install.sh 스크립트를 서비스별로 관리하여 재현 가능하게 한다.

---

# 📂 Repository Structure
```
gitops-repo/
│
├── services/               # 서비스(네임스페이스) 단위 구성
│   ├── cert-manager/
│   │   └── helm/
│   │       ├── values.yaml # Helm Chart 설정
│   │       └── install.sh  # Helm 설치/업그레이드 스크립트
│   │
│   ├── ingress-nginx/
│   │   └── helm/
│   │       ├── values.yaml
│   │       └── install.sh
│   │
│   ├── metrics-server/
│   │   └── helm/
│   │       ├── values.yaml
│   │       └── install.sh
│   │
│   ├── rancher/
│   │   └── helm/
│   │       ├── values.yaml
│   │       └── install.sh
│   │
│   ├── kafka/
│   │   ├── helm/
│   │   └── manifests/
│   │
│   ├── spark/
│   │   ├── helm/
│   │   └── manifests/
│   │
│   └── 기타 서비스/
│
└── infrastructure/          # 클러스터 공통 리소스
    ├── namespaces/
    ├── storageclass/
    ├── rbac/
    └── ingress/
```

---

# 📦 서비스 디렉터리 설명

각 서비스 디렉터리는 하나의 네임스페이스 또는 플랫폼 구성 단위를 의미합니다.

예: `services/kafka/`

- `helm/`  
  → Helm chart 배포 시 사용하는 values.yaml 관리
  → install.sh로 설치/업그레이드 재현 가능

- `manifests/`  
  → 직접 작성한 Kubernetes 리소스 관리  
  (Topic, NetworkPolicy, ConfigMap, CR 등)

---

# 📦 Helm 사용 예시
```
helm upgrade --install kafka <chart-name>
-f services/kafka/helm/values.yaml
-n kafka
```

```
cd services/kafka/helm
./install.sh
```

---

# 📦 Raw YAML 적용 예시
```
kubectl apply -f services/kafka/manifests/
```

---

# 🌱 환경 분리 확장 (필요 시)

향후 환경 분리가 필요한 경우 아래와 같이 확장 가능합니다.
```
services/kafka/
 ├── helm/
 │    ├── values-poc.yaml
 │    ├── values-dev.yaml
 │    └── values-prod.yaml
```

또는
```
environments/
 ├── poc/
 ├── dev/
 └── prod/
```

현재는 단일 환경 기준으로 관리합니다.

---

# 🚀 향후 GitOps 확장 계획

본 구조는 향후 Argo CD 기반 GitOps 도입 시  
별도 디렉터리 변경 없이 Application 단위로 바로 연동 가능하도록 설계되었습니다.

- 서비스 디렉터리 = Argo CD Application 단위
- Helm / Plain YAML 모두 지원
- Infrastructure 영역 별도 분리
- 구조 변경 없이 장기 운영 가능

---

# 🎯 저장소 설계 목표

- 서비스 책임 경계 명확화
- Helm + Raw YAML 혼합 관리 지원
- Git 기반 변경 이력 관리
- GitOps 확장 대비 구조 표준화
- 장기 운영 가능한 플랫폼 형태 유지