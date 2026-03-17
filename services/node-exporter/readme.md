image:
  repository: harbor.local/library/node-exporter
  tag: v1.8.1
  pullPolicy: IfNotPresent

hostNetwork: true
hostPID: true

tolerations:
  - operator: Exists

service:
  type: ClusterIP
  port: 9100

resources:
  requests:
    cpu: 100m
    memory: 100Mi
  limits:
    cpu: 200m
    memory: 200Mi