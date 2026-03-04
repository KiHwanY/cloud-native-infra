# 🚀 Spark Structured Streaming 배포 가이드

이 문서는 **Kubernetes Spark Operator**를 사용하여 Kafka 데이터를 실시간으로 수집하고,  
**Ceph Object Storage(S3)**에 **Delta Lake** 포맷으로 저장하는 스트리밍 파이프라인 구축 방법을 설명합니다.

---

## 🏗️ 1. 인프라 설정 (Infrastructure)

Spark 스크립트 관리 및 파일 브라우저 설정을 위한 영구 볼륨(PVC)과 관리 도구를 배포합니다.

### 📁 스토리지 구성 (PVC)

- **`spark-data-pvc`**  
  Spark 애플리케이션 소스 코드(`.py`) 저장소. 드라이버와 실행기가 공유합니다.

- **`spark-filebrowser-config-pvc`**  
  파일 브라우저의 DB 및 접속 정보를 저장하여 재시작 시에도 설정을 유지합니다.

---

### 🌐 Ceph Explorer (Filebrowser)

웹 GUI를 통해 Spark 스크립트를 업로드하고 관리합니다.

- **Service Type**: `NodePort` (Port: `30071`)
- **마운트 경로**: `/srv/spark` (실제 `spark-data-pvc`와 연결됨)

```bash
# 인프라 배포 명령어
cd ~/spark/manifests/streaming/
kubectl apply -f spark-file-browser.yaml
```

---

## ⚡ 2. Spark 스트리밍 작업 (SparkApplication)

SparkOperator를 통해 정의된 실시간 데이터 처리 작업입니다.

### 🔹 주요 사양

- **Spark Version**: `3.5.1`
- **Image**: `192.168.2.4/library/spark-streaming-custom:3.5.1-v3`
- **Connector**: Kafka, Delta Lake, AWS S3A 지원 라이브러리 내장

---

### ⚙️ 핵심 설정 (SparkConf)

| 구분     | 설정 키                         | 설명 |
|----------|----------------------------------|------|
| Delta    | `spark.sql.extensions`          | Delta Lake 세션 확장 활성화 |
| Storage  | `fs.s3a.endpoint`               | Ceph RGW 엔드포인트 연결 |
| Auth     | `fs.s3a.access.key`             | Ceph S3 액세스 키 인증 |
| PVC      | `spark.kubernetes.driver.volumes...` | `/opt/scripts` 경로에 소스 코드 마운트 |

---

## 🛠️ 3. 실행 순서 (Deployment Steps)

### Step 1: Python 스크립트 업로드

1. 브라우저에서 접속  
   ```
   http://192.168.2.36:30071
   ```
2. (로그인 없이 입장)
3. `spark/syslog_consumer.py` 파일 업로드

---

### Step 2: Spark 애플리케이션 실행

```bash
# SparkApplication 배포
kubectl apply -f spark-streaming-job.yaml
```

---

### Step 3: 실시간 모니터링

```bash
# 파드 실행 상태 확인
kubectl get pod -n spark -w

# 드라이버 로그 확인 (데이터 처리 현황)
kubectl logs -f streaming-job-test-driver -n spark
```

---

## 📊 4. 데이터 저장 구조 (Ceph S3)

성공적으로 실행되면 Ceph 버킷 내에 아래와 같은 구조로 데이터가 쌓입니다.

```
ceph-bkt-316f086e-0a26-4137-aa6e-13feea4a9d1a/
└── delta/
    └── trino_db/
        ├── _delta_log/                # Delta Lake 트랜잭션 로그
        │   └── 000000...00.json
        └── part-00000-xxx.parquet     # 실제 데이터 파일
```

---

## 💡 Trino 연동 쿼리 (예시)

저장된 데이터를 Trino에서 조회하려면 아래 DDL을 실행하세요.

```sql
CREATE TABLE delta.trino_db.kafka_log (
    log_key     VARCHAR,
    log_content VARCHAR,
    timestamp   TIMESTAMP
)
WITH (
    location = 's3a://ceph-bkt-316f086e-0a26-4137-aa6e-13feea4a9d1a/delta/trino_db/'
);
```

---

## ✅ 전체 아키텍처 요약

```
Kafka → Spark Structured Streaming → Delta Lake → Ceph S3 → Trino
```

실시간 수집 → Delta 트랜잭션 관리 → 오브젝트 스토리지 저장 → SQL 분석까지 하나의 파이프라인으로 구성됩니다.