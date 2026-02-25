# 🎡 Kafka Cluster Project (Strimzi Operator)

이 저장소는 Strimzi 오퍼레이터를 기반으로 한 카프카 클러스터의 배포 및 관리 설정을 관리합니다.

## 🛠 시스템 정보
- **Strimzi Operator Version**: `0.44.0`
- **Kafka Version**: `3.7.0`
- **Metadata State**: `KRaft`
- **Namespace**: `kafka`
- **Cluster Name**: `kafka-cluster-a`

## 🏗 인프라 구성 (NodePool)
Strimzi `KafkaNodePool` 설정을 통해 총 4개의 브로커(노드)를 운영 중입니다.

- **Pool: pool-a** (Replicas: 2)
  - `kafka-cluster-a-pool-a-0`
  - `kafka-cluster-a-pool-a-1`
- **Pool: pool-b** (Replicas: 2)
  - `kafka-cluster-a-pool-b-2`
  - `kafka-cluster-a-pool-b-3`
- **Node Role**: 모든 노드는 `controller`, `broker` 역할을 겸임합니다.

## 📑 생성된 토픽 (Topics)
현재 클러스터 내에 생성되어 운영 중인 주요 토픽입니다.
- `syslog-topic`
- `traffic-topic`

## 🚀 관리 도구 접속 (AKHQ)
- **AKHQ URL**: [http://192.168.2.36:30090](http://192.168.2.36:30090)

---

## ⚙️ 실행 및 관리 가이드
모든 작업은 `kafka` 네임스페이스에서 진행됩니다.




```bash
1. Strimzi 오퍼레이터 설치
# manifests 디렉토리 이동 후 실행
cd ~/kafka/manifests/
kubectl apply -k .

2. 카프카 클러스터 구성
# 노드 구성 및 클러스터 생성
kubectl apply -f kafka-nodepool.yaml
kubectl apply -f kafka-cluster-a.yaml

3. 토픽 세팅
kubectl apply -f topic.yaml

4. AKHQ (GUI 관리 도구) 설치
kubectl apply -f akhq-deployment.yaml
kubectl apply -f akhq-service.yaml