# Dashboard GitOps 설치 가이드라인 (Namespace: `dashboard`) 

## 1️⃣ Git Repository 구조

```
platform/
 └ dashboard/
     ├ manifests/
     │   ├ 10_namespace.yaml       # Namespace 정의
     │   ├ 20_configmap.yaml       # HTML 포함
     │   ├ 30_deployment.yaml      # Deployment 정의
     │   ├ 40_service.yaml         # Service 정의
     │   └ 50_ingress.yaml         # Ingress 정의
     ├ html/
     │   └ index.html              # configmap에 포함된것과 동일한 html 파일 
     └ readme.md                   # 안내 문서
```

> YAML 파일 순서대로 적용되도록 번호 부여 (`10_` → `50_`)
> 

---

## 2️⃣ nginx 이미지 Harbor 업로드

**권장 이미지 버전**: `nginx:1.27.4-alpine`

```
# 외부에서 pull
docker pull nginx:1.27.4-alpine

# Harbor tag
docker tag nginx:1.27.4-alpine harbor.local/library/nginx/nginx:1.27.4-alpine

# Harbor login & push
docker login harbor.local
docker push harbor.local/library/nginx/nginx:1.27.4-alpine
```

> 이제 K8s에서 `image: harbor.local/library/nginx/nginx:1.27.4-alpine`로 배포 가능
> 

---

## 3️⃣ Namespace (10_namespace.yaml)

```
apiVersion: v1
kind: Namespace
metadata:
  name: dashboard
```

> 먼저 생성되어야 ConfigMap, Deployment 등에서 namespace 오류가 발생하지 않음
> 

---

## 4️⃣ ConfigMap (20_configmap.yaml)

```
apiVersion: v1
kind: ConfigMap
metadata:
  name: dashboard-html
  namespace: dashboard
data:
  index.html:|
    <!DOCTYPE html>
    <html>
    <head>
      <title>Data Platform Dashboard</title>
      <style>
        body{ font-family: Arial; background:#f5f6fa; text-align:center; }
        .container{ display:grid; grid-template-columns: repeat(3,200px); gap:20px; justify-content:center; margin-top:40px; }
        .card{ background:white; padding:20px; border-radius:10px; box-shadow:0 2px 6px rgba(0,0,0,0.2); }
        a{ text-decoration:none; font-weight:bold; color:#2f3640; }
      </style>
    </head>
    <body>
      <h1>Kubernetes Data Platform</h1>
      <p>Cluster Service Dashboard</p>
      <div class="container">
        <div class="card"><a href="http://harbor.192.168.2.240.sslip.io">Harbor</a></div>
        <div class="card"><a href="http://gitlab.192.168.2.240.sslip.io">GitLab</a></div>
        <div class="card"><a href="http://superset.192.168.2.240.sslip.io">Superset</a></div>
        <div class="card"><a href="http://grafana.192.168.2.240.sslip.io">Grafana</a></div>
        <div class="card"><a href="http://kafka.192.168.2.240.sslip.io">Kafka UI</a></div>
        <div class="card"><a href="http://headlamp.192.168.2.240.sslip.io">Headlamp</a></div>
      </div>
    </body>
    </html>
```

> HTML 전체를 ConfigMap에 포함 → Deployment에서 `/usr/share/nginx/html`에 mount
> 

---

## 5️⃣ Deployment (30_deployment.yaml)

```
apiVersion: apps/v1
kind: Deployment
metadata:
  name: dashboard
  namespace: dashboard
spec:
  replicas: 1
  selector:
    matchLabels:
      app: dashboard
  template:
    metadata:
      labels:
        app: dashboard
    spec:
      containers:
      - name: nginx
        image: harbor.local/library/nginx/nginx:1.27.4-alpine
        ports:
        - containerPort: 80
        volumeMounts:
        - name: html
          mountPath: /usr/share/nginx/html
      volumes:
      - name: html
        configMap:
          name: dashboard-html
```

---

## 6️⃣ Service (40_service.yaml)

```
apiVersion: v1
kind: Service
metadata:
  name: dashboard
  namespace: dashboard
spec:
  selector:
    app: dashboard
  ports:
  - port: 80
    targetPort: 80
```

---

## 7️⃣ Ingress (50_ingress.yaml)

```
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: dashboard
  namespace: dashboard
spec:
  ingressClassName: nginx
  rules:
  - host: dashboard.192.168.2.240.sslip.io
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: dashboard
            port:
              number: 80
```

> `sslip.io` 사용 → DNS 없이 외부에서 접속 가능
> 

---

## 8️⃣ 배포 적용

```
kubectl apply -f platform/dashboard/manifests/
```

확인

```
kubectl get pods-n dashboard
kubectl get svc-n dashboard
kubectl get ingress-n dashboard
```

접속

```
http://dashboard.192.168.2.240.sslip.io
```

---

## 9️⃣ GitOps 적용

- Git repo: `platform/dashboard`
- ArgoCD Application 경로: `platform/dashboard/manifests`
- Push → ArgoCD sync → 자동 배포

> 모든 YAML 파일 Git으로 관리 → 배포 재현성 100%