
# 🚀 Spark Structured Streaming 배포 가이드

이 문서는 **Kubernetes Spark Operator**를 사용하여 Kafka 데이터를 실시간으로 수집하고,

**Ceph Object Storage(S3)**에 **Delta Lake** 포맷으로 저장하는 스트리밍 파이프라인 구축 방법을 설명합니다.

또한 본 가이드에는 **Spark Operator 구축**, **RBAC 설정**, **인프라 구성**, **스트리밍 애플리케이션 배포** 절차를 함께 포함하여

운영 환경에서 재현 가능한 형태로 정리하였습니다.

----------

## 🏗️ 1. Spark Operator 구축 (Spark Operator Setup)

`SparkApplication`을 Kubernetes에서 실행하기 위해 먼저 **Spark Operator**와 관련 리소스를 구성합니다.

----------

### 📁 1-1. 네임스페이스 생성

Spark Operator와 실제 Spark 작업 실행 영역을 분리하기 위해 네임스페이스를 생성합니다.

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: spark-operator
---
apiVersion: v1
kind: Namespace
metadata:
  name: spark

```

적용:

```
kubectl apply -f 00-namespace.yaml

```

----------

### ⚙️ 1-2. Spark Operator CRD 설치 (v2.4 기준)

Spark Operator 2.4.0부터는 기존 `SparkApplication`, `ScheduledSparkApplication` 외에

**SparkConnect CRD**까지 함께 설치해야 합니다.

```
mkdir -p manifests/spark-operator/crds

curl -L -o manifests/spark-operator/crds/sparkapplications.yaml \\
<https://raw.githubusercontent.com/kubeflow/spark-operator/release-2.4/charts/spark-operator-chart/crds/sparkoperator.k8s.io_sparkapplications.yaml>

curl -L -o manifests/spark-operator/crds/scheduledsparkapplications.yaml \\
<https://raw.githubusercontent.com/kubeflow/spark-operator/release-2.4/charts/spark-operator-chart/crds/sparkoperator.k8s.io_scheduledsparkapplications.yaml>

curl -L -o manifests/spark-operator/crds/sparkconnects.yaml \\
<https://raw.githubusercontent.com/kubeflow/spark-operator/release-2.4/charts/spark-operator-chart/crds/sparkoperator.k8s.io_sparkconnects.yaml>

kubectl apply --server-side -f manifests/spark-operator/crds/

```

확인:

```
kubectl get crd | grep spark

```

----------

### 🔐 1-3. Spark Operator RBAC 구성

### 1) Operator ServiceAccount

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: spark-operator
  namespace: spark-operator

```

### 2) ClusterRole + ClusterRoleBinding

Spark Operator가 `SparkApplication` 리소스와 Pod, Service, ConfigMap 등을 제어할 수 있도록

`ClusterRole` 및 `ClusterRoleBinding`을 구성합니다.

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: spark-operator-controller
rules:
  - apiGroups: ["sparkoperator.k8s.io"]
    resources:
      - sparkapplications
      - sparkapplications/status
      - scheduledsparkapplications
      - scheduledsparkapplications/status
      - sparkconnects
      - sparkconnects/status
    verbs: ["*"]

  - apiGroups: [""]
    resources:
      - pods
      - pods/log
      - services
      - configmaps
      - secrets
      - events
    verbs: ["*"]

  - apiGroups: ["coordination.k8s.io"]
    resources: ["leases"]
    verbs: ["*"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: spark-operator-controller
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: spark-operator-controller
subjects:
  - kind: ServiceAccount
    name: spark-operator
    namespace: spark-operator

```

----------

### 🚀 1-4. Spark Operator Deployment (운영용 HA)

운영 환경에서는 **고가용성(HA)** 확보를 위해 Operator를 2개 이상으로 구성하고,

Leader Election을 활성화하여 하나의 인스턴스만 제어권을 갖도록 설정합니다.

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: spark-operator
  namespace: spark-operator
  labels:
    app: spark-operator
spec:
  replicas: 2
  revisionHistoryLimit: 10
  selector:
    matchLabels:
      app: spark-operator
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 25%
      maxUnavailable: 25%
  template:
    metadata:
      labels:
        app: spark-operator
    spec:
      serviceAccountName: spark-operator

      affinity:
        podAntiAffinity:
          preferredDuringSchedulingIgnoredDuringExecution:
            - weight: 100
              podAffinityTerm:
                topologyKey: kubernetes.io/hostname
                labelSelector:
                  matchLabels:
                    app: spark-operator

      containers:
        - name: controller
          image: harbor.local/library/spark-operator-controller:2.4.0
          imagePullPolicy: IfNotPresent
          args:
            - controller
            - start
            - --namespaces=spark,airflow
            - --leader-election=true
            - --leader-election-lock-namespace=spark-operator
            - --leader-election-lock-name=spark-operator-lock
            - --enable-metrics=true
            - --metrics-bind-address=:8080
            - --health-probe-bind-address=:8081

          ports:
            - name: metrics
              containerPort: 8080
              protocol: TCP
            - name: health
              containerPort: 8081
              protocol: TCP

          resources:
            requests:
              cpu: 200m
              memory: 512Mi
            limits:
              cpu: 1000m
              memory: 1Gi

          startupProbe:
            httpGet:
              path: /healthz
              port: 8081
              scheme: HTTP
            periodSeconds: 5
            timeoutSeconds: 3
            failureThreshold: 30

          livenessProbe:
            httpGet:
              path: /healthz
              port: 8081
              scheme: HTTP
            initialDelaySeconds: 30
            periodSeconds: 10
            timeoutSeconds: 3
            failureThreshold: 6

          readinessProbe:
            httpGet:
              path: /readyz
              port: 8081
              scheme: HTTP
            initialDelaySeconds: 15
            periodSeconds: 10
            timeoutSeconds: 3
            failureThreshold: 6

```

적용:

```
kubectl apply -f 03-spark-operator-deployment.yaml
kubectl -n spark-operator get pod -w
```

----------

### 👤 1-5. Spark 작업용 RBAC (`spark` namespace)

실제 SparkApplication 드라이버/실행기가 사용할 `ServiceAccount`와 `Role`을 설정합니다.

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: spark-sa
  namespace: spark
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: spark-driver-role
  namespace: spark
rules:
  - apiGroups: [""]
    resources: ["pods","pods/log","services","configmaps","secrets","events"]
    verbs: ["*"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: spark-driver-rb
  namespace: spark
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: spark-driver-role
subjects:
  - kind: ServiceAccount
    name: spark-sa
    namespace: spark

```

----------

## 🏗️ 2. 인프라 설정 (Infrastructure)

Spark 스크립트 관리 및 파일 브라우저 설정을 위한 영구 볼륨(PVC)과 관리 도구를 배포합니다.

### 📁 스토리지 구성 (PVC)

-   **`spark-data-pvc`**
    
    Spark 애플리케이션 소스 코드(`.py`) 저장소입니다. 드라이버와 실행기가 공유합니다.
    
-   **`spark-filebrowser-config-pvc`**
    
    파일 브라우저의 DB 및 접속 정보를 저장하여 재시작 시에도 설정을 유지합니다.
    

----------

### 🌐 Ceph Explorer (Filebrowser)

웹 GUI를 통해 Spark 스크립트를 업로드하고 관리합니다.

-   **Service Type**: `NodePort`
-   **Port**: `30071`
-   **마운트 경로**: `/srv/spark` (`spark-data-pvc`와 연결됨)

```
# 인프라 배포 명령어
cd ~ /spark/manifests/streaming/
kubectl apply -f spark-file-browser.yaml

```

----------

## ⚡ 3. Spark 스트리밍 작업 (SparkApplication)

Spark Operator를 통해 정의된 실시간 데이터 처리 작업입니다.

### 🔹 주요 사양

-   **Spark Version**: `3.5.1`
-   **Image**: `192.168.2.4/library/spark-streaming-custom:3.5.1-v3`
-   **Connector**: Kafka, Delta Lake, AWS S3A 지원 라이브러리 내장

----------

### ⚙️ 핵심 설정 (SparkConf)

| 구분| 설정 키 | 설명 |  
|---|---|---|  
| Delta| spark.sql.extensions | Delta Lake 세션 확장 활성화|  
| Storage| fs.s3a.endpoint | Ceph RGW 엔드포인트 연결|  
| Auth| fs.s3a.access.key | Ceph S3 액세스 키 인증 |
| PVC| spark.kubernetes.driver.volumes... | /opt/scripts 경로에 소스 코드 마운트 |

----------

## 🛠️ 4. 실행 순서 (Deployment Steps)

### Step 1. Python 스크립트 업로드

1.  브라우저에서 아래 주소로 접속합니다.
```
<http://192.168.2.36:30071> 
```

1.  로그인 없이 입장합니다.
2.  `spark/syslog_consumer.py` 파일을 업로드합니다.
----------

### Step 2. Spark 애플리케이션 실행

```
# SparkApplication 배포
kubectl apply -f spark-streaming-job.yaml
```

----------

## ✅ 정리

위 절차를 통해 다음 구성을 재현할 수 있습니다.

-   Kubernetes 기반 **Spark Operator 운영 환경 구축**
-   `SparkApplication` 실행을 위한 **네임스페이스 및 RBAC 분리**
-   Filebrowser 기반 **Spark 스크립트 업로드 환경 구성**
-   Kafka → Spark Structured Streaming → Ceph(S3) → Delta Lake로 이어지는 **실시간 데이터 처리 파이프라인 배포**
