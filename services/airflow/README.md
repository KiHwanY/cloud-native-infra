# Airflow & Spark on Kubernetes 구축 가이드


## 1. GitOps Repository 구조


services/airflow/
│
├─ helm/
│ ├─ install.sh
│ └─ values.yaml
│
├─ manifests/
 ├─ 10_airflow_file_browser.yaml
 ├─ 20_airflow-pvc.yaml
 └─ spark/
  ├─ 10_airflow-spark-role.yaml
  └─ 20_airflow-spark-binding.yaml


---

## 2. Harbor Repository 구조

- Airflow Images  
  `harbor.local/library/apache/airflow:2.10.5`

- Redis
  `harbor.local/library/redis:7.2`

- Spark Images  
  `harbor.local/library/custom-spark-3.5.1:v1.1`

- Helm Chart (OCI)  
  `oci://harbor.local/helm-chart/airflow:1.15.0`

- PostgreSQL
  `harbor.local/library/postgresql:16`

---

경로

```
services/airflow/mainfests/
```

## 3. Airflow PVC 설정

```bash
	kubectl apply -f 10_airflow-pvc.yaml
``` 

## 4. Airflow file browser 설정

```bash
	kubectl apply -f 20_airflow_file_browser.yaml
```

## 5. Helm 설정 (values.yaml)

경로

```
services/airflow/helm/
```
설정

```yaml
images:
  airflow:
    repository: 192.168.2.4/library/airflow
    tag: 2.10.5
  redis:
    repository: 192.168.2.4/library/redis
    tag: '7.2'

executor: "CeleryExecutor"

webserver:
  defaultUser:
    username: admin
    password: admin123
    role: Admin
  service:
    type: NodePort
    ports:
      - name: airflow-ui
        port: 8080
        nodePort: 30080

postgresql:
  enabled: true
  image:
    registry: 192.168.2.4
    repository: library/postgresql
    tag: "16"
  primary:
    persistence:
      enabled: true
      storageClass: "rook-ceph-block"
      size: 8Gi

redis:
  enabled: true
  persistence:
    enabled: true
    storageClassName: "rook-ceph-block"
    size: 2Gi

dags:
  persistence:
    enabled: true
    storageClassName: "rook-cephfs"
    accessMode: ReadWriteMany
    size: 2Gi

logs:
  persistence:
    enabled: true
    storageClassName: "rook-cephfs"
    existingClaim: airflow-logs-manual-pvc
    size: 5Gi
```
## 6. Helm 설치

경로

```
services/airflow/helm/install.sh
```

내용

```yaml
# 1. 변수 설정
NAMESPACE=airflow
RELEASE_NAME=airflow
REGISTRY=harbor.local
CHART_VERSION=1.15.0  # 사용할 차트 버전 명시

# 2. Harbor 로그인
helm registry login $REGISTRY

# 3. 설치 및 업그레이드 실행
helm upgrade --install $RELEASE_NAME \
  oci://$REGISTRY/helm-chart/airflow \
  --version $CHART_VERSION \
  --namespace $NAMESPACE \
  --create-namespace \
  -f values.yaml

```

## 7. Airflow 대시보드 접속
url: 192.168.2.36:30080
id : admin
pw : admin123



# Airflow-Spark 설정

## 1. Airflow 권한 부여

### 1-1. Airflow가 Spark 파드 생성할 수 있도록 권한 부여

경로

```
services/airflow/manifests/spark/
```

```bash
kubectl apply -f 10_airflow-spark-role.yaml
kubectl apply -f 20_airflow-spark-binding.yaml

```

### 1-2. Spark 드라이버가 워커 파드들을 스스로 k8s에 생성하고 삭제할 수 있도록 sa부여

```bash
    kubectl create serviceaccount spark -n airflow
```

### 1-3. sa에 관리자 권한 부여

```bash
    kubectl create rolebinding spark-admin --clusterrole=admin --serviceaccount=airflow:spark -n airflow
```

### 1-4. spark 드라이버가 airflow 네임스페이스에서 파드 조작할 수 있도록 권한 부여

```bash
    kubectl create rolebinding spark-operator-airflow-admin --clusterrole=admin --serviceaccount=spark-operator:spark-operator -n airflow
```


### 1-5. ceph explorer 권한 뚫어주기

```bash
    kubectl exec ceph-explorer -n airflow -- chmod -R 777 /srv
```

### 1-6. Airflow에게 spark작업을 생성할 수 있도록 권한주기

```bash
    kubectl create rolebinding airflow-worker-spark-admin --clusterrole=admin --serviceaccount=airflow:airflow-worker -n airflow
```

### 1-7. ceph-explorer(cephFS) 소유자를 UID 185(Spark 유저)로 강제 변경

```bash
    kubectl exec ceph-explorer -n airflow -- chown -R 185:185 /srv
```
