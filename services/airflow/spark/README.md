# Dockerfile
스파크 파드를 띄울 때 적용될 이미지, 권한문제 등 때문에 커스텀해서 사용중
추후 Python파일까지 한번에 이미지로 올릴 예정


# ceph-s3-reader-job.yaml
airflow가 새로 태어나는 스파크 파드에게 쥐여줄 작업 지시서
spark 이미지는 추가로 커스텀하여 (S3, delta 라이브러리 추가 )Harbor에 업로드 하였습니다
apply 용은 아니고 그냥 airflow가 알아서 띄워줍니다


# airflow-spark-role.yaml, airflow-spark-binding.yaml
airflow가 spark파드를 생성할 수 있도록 권한주기 (차례대로 apply)


# spark 파드한테 권한주기
## spark 드라이버가 워커 파드들을 스스로 k8s에 생성하고 삭제할 수 있도록 sa부여
kubectl create serviceaccount spark -n airflow
## sa에 관리자 권한 부여
kubectl create rolebinding spark-admin --clusterrole=admin --serviceaccount=airflow:spark -n airflow
## spark 드라이버가 airflow 네임스페이스에서 파드 조작할 수 있게
kubectl create rolebinding spark-operator-airflow-admin --clusterrole=admin --serviceaccount=spark-operator:spark-operator -n airflow


# spark operator 수정 (클러스터 전체를 감시 하도록)
kubectl edit deploy spark-operator -n spark-operator
containers-args의 namespaces삭제 (모든 클러스터 감시해야함)


# ceph explorer 권한 뚫어주기
kubectl exec ceph-explorer -n airflow -- chmod -R 777 /srv


# Airflow에게 spark작업을 생성할 수 있도록 권한주기
kubectl create rolebinding airflow-worker-spark-admin --clusterrole=admin --serviceaccount=airflow:airflow-worker -n airflow

# ceph-explorer(cephFS) 소유자를 UID 185(Spark 유저)로 강제 변경
kubectl exec ceph-explorer -n airflow -- chown -R 185:185 /srv


# 현재 CephFS 구조(지금은 CephFS를 사용중이지만 나중에 git sync? 등을 사용 해도 됨)
/opt/airflow/dags/
 ├── spark_s3_dag.py                   # Airflow 에서 실제로 실행될 Dag
 ├── scripts/
 │    └── read_s3.py                   # Spark가 실제로 실행할 파이썬 데이터 추출 코드 (지금은 단순 로그출력이지만 통계를 내야함)
 └── yaml/
      └── ceph-s3-reader-job.yaml      # Airflow가 K8s로 쏠 Spark 작업 지시서

여기서 read_s3.py말고 다른걸 읽게하고 싶으면 yaml을 수정하면 되빈다