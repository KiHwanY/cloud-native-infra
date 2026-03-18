# Rook-Ceph 스토리지 플랫폼 구축 가이드

## 1. 개요

Rook-Ceph는 온프레미스 Kubernetes 환경에서 블록(RBD), 공유 파일 시스템(CephFS), 객체(Object/S3) 스토리지를 모두 제공하는 클라우드 네이티브 분산 스토리지 솔루션입니다.
특히 **Rook 오퍼레이터(Operator) 패턴**을 채택하여, 복잡한 Ceph 스토리지의 배포, 관리, 확장 및 상태 모니터링을 Kubernetes 네이티브 방식으로 자동화합니다.

본 가이드는 다음 환경을 기준으로 작성되었습니다.

- **Kubernetes Cluster**
  - Master: 1 (192.168.2.9)
  - Worker: 5
- **Storage Nodes:** Worker 3, 4, 5 (전용 디스크 장착 및 `role=ceph` 레이블 적용)
- **설치 방식:** Pure Manifests (YAML) 기반 Rook Operator 배포
- **Container Registry:** Harbor (`192.168.2.4` / `harbor.local`)

## 2. GitOps Repository 구조

```jsx
data-platform/
│
├─ services/rook-ceph/                       # [인프라 본체 (공장) 영역]
│   ├─ README.md                             # 인프라 구성 및 배포 가이드 (현재 문서)
│   └─ manifests/                            # K8s 배포용 YAML 파일 모음
│       ├─ 01-setup/                         # 1단계: K8s 오퍼레이터 및 드라이버
│       │   ├─ 10_crds.yaml
│       │   ├─ 11_common.yaml
│       │   ├─ 12_csi-operator.yaml          # (순서 승격: CSI 드라이버 우선 설치)
│       │   └─ 13_operator.yaml
│       │
│       ├─ 02-cluster/                       # 2단계: Ceph 클러스터 및 도구
│       │   ├─ 20_cluster.yaml
│       │   ├─ 21_toolbox.yaml
│       │   ├─ 22_dashboard-external-https.yaml
│       │   └─ 23_ceph-dashboard-ingress.yaml # (대시보드 외부 접속용)
│       │
│       └─ 03-storage-backend/               # 3단계: 스토리지 엔진 (S3, CephFS 본체)
│           ├─ 30_object-store.yaml          # S3 본체 (RGW)
│           ├─ 31_object-user.yaml           # S3 유저 키 발급
│           └─ 40_filesystem.yaml            # 공유 파일 시스템(CephFS) 본체
│
└─ storageclass/rook-ceph/                   # [스토리지 프로비저닝 (자판기) 영역]
    │
    ├─ 10-cephfs/                            # 공유 폴더 자판기
    │   └─ storageclass-fs.yaml
    │
    └─ 20-rbd/                               # 단일 블록 스토리지 자판기
        └─ storageclass-rbd.yaml
```

## 3. Harbor Repository 구조

**Container Images**

- `harbor.local/library/rook-ceph/csi-snapshotter:v8.4.0`
- `harbor.local/library/rook-ceph/csi-resizer:v2.0.0`
- `harbor.local/library/rook-ceph/csi-provisioner:v6.0.0`
- `harbor.local/library/rook-ceph/csi-node-driver-registrar:v2.15.0`
- `harbor.local/library/rook-ceph/csi-attacher:v4.10.0`
- `harbor.local/library/rook-ceph/ceph-csi-operator:v0.5.0`
- `harbor.local/library/rook-ceph/cephcsi:v3.16.0`
- `harbor.local/library/rook-ceph/ceph:v19.2.3`
- `harbor.local/library/rook-ceph/rook-ceph:v1.19.1`

> _(참고: 클러스터 구성에 필요한 CSI 관련 보조 이미지들도 Harbor에 함께 미러링되어야 합니다.)_

## 4. 사전 준비 (인터넷 환경 및 노드 설정)

**4.1 Ceph 이미지 다운로드 및 Harbor 업로드**

Bash

```jsx
# 1. 외부 이미지 다운로드
docker pull rook/ceph:v1.19.1
docker pull quay.io/ceph/ceph:v19.2.3
docker pull quay.io/cephcsi/cephcsi:v3.16.0
docker pull quay.io/cephcsi/ceph-csi-operator:v0.5.0
docker pull registry.k8s.io/sig-storage/csi-provisioner:v6.0.0
docker pull registry.k8s.io/sig-storage/csi-resizer:v2.0.0
docker pull registry.k8s.io/sig-storage/csi-snapshotter:v8.4.0
docker pull registry.k8s.io/sig-storage/csi-attacher:v4.10.0
docker pull registry.k8s.io/sig-storage/csi-node-driver-registrar:v2.15.0

# 2. 이미지 태깅
docker tag rook/ceph:v1.19.1 harbor.local/library/rook-ceph/rook-ceph:v1.19.1
docker tag quay.io/ceph/ceph:v19.2.3 harbor.local/library/rook-ceph/ceph:v19.2.3
docker tag quay.io/cephcsi/cephcsi:v3.16.0 harbor.local/library/rook-ceph/cephcsi:v3.16.0
docker tag quay.io/cephcsi/ceph-csi-operator:v0.5.0 harbor.local/library/rook-ceph/ceph-csi-operator:v0.5.0
docker tag registry.k8s.io/sig-storage/csi-provisioner:v6.0.0 harbor.local/library/rook-ceph/csi-provisioner:v6.0.0
docker tag registry.k8s.io/sig-storage/csi-resizer:v2.0.0 harbor.local/library/rook-ceph/csi-resizer:v2.0.0
docker tag registry.k8s.io/sig-storage/csi-snapshotter:v8.4.0 harbor.local/library/rook-ceph/csi-snapshotter:v8.4.0
docker tag registry.k8s.io/sig-storage/csi-attacher:v4.10.0 harbor.local/library/rook-ceph/csi-attacher:v4.10.0
docker tag registry.k8s.io/sig-storage/csi-node-driver-registrar:v2.15.0 harbor.local/library/rook-ceph/csi-node-driver-registrar:v2.15.0

# 3. Harbor 레지스트리로 Push
docker push harbor.local/library/rook-ceph/rook-ceph:v1.19.1
docker push harbor.local/library/rook-ceph/ceph:v19.2.3
docker push harbor.local/library/rook-ceph/cephcsi:v3.16.0
docker push harbor.local/library/rook-ceph/ceph-csi-operator:v0.5.0
docker push harbor.local/library/rook-ceph/csi-provisioner:v6.0.0
docker push harbor.local/library/rook-ceph/csi-resizer:v2.0.0
docker push harbor.local/library/rook-ceph/csi-snapshotter:v8.4.0
docker push harbor.local/library/rook-ceph/csi-attacher:v4.10.0
docker push harbor.local/library/rook-ceph/csi-node-driver-registrar:v2.15.0
```

## 5. 인프라 본체 배포 (Services)

Rook 오퍼레이터를 통해 Ceph 클러스터와 S3 백엔드를 순차적으로 배포합니다. 사설망 환경이므로 각 Manifest 파일 내의 이미지 경로가 `harbor.local`로 지정되어 있어야 합니다.

- **경로:** `data-platform/services/rook-ceph/manifests`

**주요 설정 예시 (이미지 경로 확인)**
배포 전, `01-setup/13_operator.yaml` 및 `02-cluster/20_cluster.yaml` 등에 Harbor 레지스트리 주소가 올바르게 매핑되었는지 확인합니다.

YAML

```jsx
# 20_cluster.yaml 예시
spec:
  cephVersion:
    image: harbor.local/library/rook-ceph/ceph:v19.2.3
```

**5.1 오퍼레이터 및 CSI 드라이버 설치**
Rook 오퍼레이터와 K8s 스토리지를 연결할 CSI 드라이버를 배포합니다.

Bash

```jsx
cd data-platform/services/rook-ceph/manifests
kubectl apply -f 01-setup/
```

**5.2 클러스터 본체 설치**
OSD 디스크를 묶어 실제 Ceph 클러스터를 구성합니다.

Bash

`kubectl apply -f 02-cluster/`

> _참고: 클러스터 구성은 디스크 포맷 등으로 인해 수 분이 소요될 수 있습니다. `kubectl -n rook-ceph get cephcluster` 명령으로 상태가 `HEALTH_OK`가 될 때까지 대기합니다._

**5.3 오브젝트 스토리지 (S3/RGW) 백엔드 설치**
S3 호환 스토리지를 위한 RGW 인스턴스와 접속 유저(Access/Secret Key)를 생성합니다.

Bash

```jsx
kubectl apply -f 03-storage-backend/
```

## 6. 스토리지 클래스 (StorageClass) 배포

클러스터가 안정화되면, 애플리케이션(Pod)들이 동적으로 디스크를 할당받을 수 있도록 타입별 StorageClass를 배포합니다.

- **경로:** `data-platform/storageclass/rook-ceph/csi`

**6.1 공유 파일 시스템 (CephFS) 프로비저닝**
여러 Pod가 동시에 읽고 쓸 수 있는 `ReadWriteMany` 볼륨 자판기를 생성합니다.

Bash

```jsx
cd ../../../../data-platform/storageclass/rook-ceph/csi
kubectl apply -f cephfs/filesystem.yaml
kubectl apply -f cephfs/storageclass-fs.yaml
```

**6.2 블록 스토리지 (RBD) 프로비저닝**
단일 Pod가 독점하여 사용하는 고성능 `ReadWriteOnce` 볼륨 자판기를 생성합니다.

Bash

```jsx
kubectl apply -f rbd/storageclass-rbd.yaml
```

---

## 7. 주요 매니페스트 설정 예시 (참고용)

위 5, 6번 과정에서 실행되는 주요 스토리지 타입별 야믈 파일의 핵심 설정 내용입니다.

**7.1 Object Storage (S3 / RGW)**

- 용도: Trino 및 Delta Lake 연동을 위한 S3 호환 스토리지
- `30_object-store.yaml` 파일 내 노드 어피니티 설정

YAML

```jsx
apiVersion: ceph.rook.io/v1
kind: CephObjectStore
metadata:
  name: ceph-store
  namespace: rook-ceph
spec:
  # ... (생략) ...
  gateway:
    port: 80
    instances: 1
    placement:
      nodeAffinity:
        requiredDuringSchedulingIgnoredDuringExecution:
          nodeSelectorTerms:
          - matchExpressions:
            - key: role
              operator: In
              values:
              - ceph
```

- `31_object-user.yaml` 파일 내 접속 계정 생성

YAML

```jsx
apiVersion: ceph.rook.io / v1;
kind: CephObjectStoreUser;
metadata: name: delta - user;
namespace: rook - ceph;
spec: store: ceph - store;
displayName: "Delta Lake Spark User";
```

## 8. 설치 검증

**8.1 Pod 및 서비스 상태 확인**

Bash

```jsx
kubectl get pods -n rook-ceph
kubectl get svc -n rook-ceph
```

정상 상태 시 `osd`, `mon`, `mgr`, `rgw`, `mds` 파드들이 모두 `Running`이어야 합니다.

**8.2 StorageClass 확인**

Bash

```jsx
kubectl get sc
```

**결과 예시:**

Plaintext

```jsx
NAME              PROVISIONER                     RECLAIMPOLICY   VOLUMEBINDINGMODE
rook-ceph-block   rook-ceph.rbd.csi.ceph.com      Delete          Immediate
rook-cephfs       rook-ceph.cephfs.csi.ceph.com   Delete          Immediate
```

## 9. S3 Access Key 추출 및 테스트

Delta Lake 및 Trino에서 사용할 S3 인증 키를 추출합니다.

Bash

```jsx
# Access Key
kubectl -n rook-ceph get secret rook-ceph-object-user-ceph-store-delta-user -o jsonpath='{.data.AccessKey}' | base64 --decode && echo

# Secret Key
kubectl -n rook-ceph get secret rook-ceph-object-user-ceph-store-delta-user -o jsonpath='{.data.SecretKey}' | base64 --decode && echo
```

추출한 키를 활용하여 Ceph 대시보드에서 `delta-lake-bucket`을 생성합니다.

## 10. 운영 시 고려사항

- **디스크 초기화 (Wipe):** OSD로 사용할 디스크(예: `vdb`)는 파티션이나 파일 시스템이 없는 완벽한 Raw 디스크 상태여야 합니다.
- **TOO_MANY_PGS 경고:** 풀(Pool) 생성 시 PG(Placement Group) 개수가 OSD당 권장치를 초과하면 대시보드에 경고가 발생할 수 있습니다. 이는 POC 환경에서 성능에 치명적이지 않으며, Ceph Autoscaler가 자동으로 조절하거나 `ceph config` 명령어로 임계치를 조정할 수 있습니다.
- **S3 연동 설정:** Trino 등에서 S3 호환 API로 접근할 때 반드시 `path-style-access=true` 옵션을 활성화해야 합니다.

## 11. 다음 단계

Ceph 스토리지 구성이 완료되면 다음 플랫폼 컴포넌트와 연동합니다.

- **Trino 연동:** `delta.properties` 구성 및 쿼리 테스트
- **Delta Lake (Spark):** S3 데이터 적재 테스트
- **MinIO Console:** S3 버킷 파일 브라우저 UI 구축

