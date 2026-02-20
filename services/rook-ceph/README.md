# Rook-Ceph Infrastructure 구성 가이드

본 디렉터리는 ELUNA 데이터플랫폼의 통합 스토리지 구성을 위한 리소스를 포함합니다.

## 📌 주요 특징
- **자원 격리**: OSD, MDS, RGW 파드를 `k8s-worker3, 4, 5` 노드로 격리하여 분석 노드(worker1, 2) 자원 보장.
- **다중 스토리지**: RBD(RWO), CephFS(RWX), RGW(S3) 동시 지원.

## 🚀 배포 순서 (인터넷 차단 환경 대응)

반드시 아래 순서대로 `kubectl create`를 수행하십시오.

### 1. 기반 인프라 구축
```bash
cd services/rook-ceph/manifests

kubectl create -f crds.yaml -f common.yaml -f csi-operator.yaml -f operator.yaml
# Operator 파드가 Running 상태가 된 것을 확인 후 다음 진행
kubectl create -f cluster.yaml


