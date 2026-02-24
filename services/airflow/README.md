# 1. 저장소 업데이트 (한 번 더 확인)
helm repo add apache-airflow https://airflow.apache.org
helm repo update

# 2. 네임스페이스 생성
kubectl create namespace airflow

# 3. 설치 (values.yaml 파일경로에서 실행), 오류날시 Harbor에 Postgresql 16버전 올라가있는지 확인 필요
helm install airflow apache-airflow/airflow \
	 --version 1.15.0 \
	 --namespace airflow \
	 -f values.yaml

# 4. 접속
url : 192.168.2.36:30080
id : admin
pw : admin123