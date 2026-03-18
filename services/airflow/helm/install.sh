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
