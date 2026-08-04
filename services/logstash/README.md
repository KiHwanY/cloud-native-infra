# Logstash standby deployment

이 디렉터리는 향후 로그 수집 요청에 대비해 Logstash만 먼저 기동하는 대기형 구성을 관리한다.
현재 파이프라인은 Beats(`5044/TCP`)와 JSON Lines TCP(`5000/TCP`) 입력을 열고,
수신 이벤트를 컨테이너 표준 출력으로만 전달한다. Kafka 및 검색 저장소와는 아직 연계하지 않는다.

## 구성

- Image: `harbor.local/library/logstash/logstash-oss:9.4.2`
- Namespace: `logging`
- Replica: `0` (대기 상태, 필요 시 `1`로 변경)
- API: `9600/TCP` (ClusterIP 내부 접근 전용)
- Persistent Queue: Ceph RBD 5Gi, 최대 사용량 1Gi
- Pipeline input: Beats 5044, JSON Lines TCP 5000
- Pipeline output: stdout

## 이미지 미러링

클러스터는 내부 Harbor 이미지를 사용한다. 최초 배포 전에 아래 스크립트를 실행한다.

```bash
cd services/logstash
bash mirror-image.sh
```

## 로컬 렌더링

```bash
kubectl kustomize services/logstash/manifests
```

## 배포 후 확인

```bash
kubectl -n logging rollout status deployment/logstash --timeout=5m
kubectl -n logging get pod,service,pvc
kubectl -n logging port-forward service/logstash 9600:9600
curl http://127.0.0.1:9600/
```

TCP 입력 확인은 별도 터미널에서 실행한다.

```bash
kubectl -n logging port-forward service/logstash 5000:5000
printf '{"message":"logstash-standby-smoke-test"}\n' | nc 127.0.0.1 5000
kubectl -n logging logs deployment/logstash --tail=100
```

실제 연계 시 `manifests/pipeline/standby.conf`의 출력을 OpenSearch/Elasticsearch로 변경하고,
필요하면 Kafka input을 추가한다. 인증정보는 ConfigMap에 넣지 않고 Infisical 또는
Kubernetes Secret을 통해 환경변수로 주입한다.
