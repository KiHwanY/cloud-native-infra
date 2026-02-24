## 💾 0. 사전 기반 시설 (Storage Class)
카프카 데이터가 물리적으로 저장될 공간을 정의합니다. 깃허브 원격 파일 대신 로컬에 관리 중인 YAML을 사용하여 인프라 일관성을 유지합니다.

### Local Path Provisioner 설치
이 단계가 완료되어야 카프카의 PVC(Persistent Volume Claim)가 정상적으로 `Pending` 상태를 벗어납니다.

```bash
# 1. 저장소 설정 디렉토리로 이동
cd ~/storageclass/local-path/

# 2. 로컬 구성 파일을 사용하여 배포
kubectl apply -f local-path-storage.yaml