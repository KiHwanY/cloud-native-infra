#!/bin/bash

# Harbor OCI 레지스트리에서 Tempo 헬름 차트 설치
helm upgrade --install tempo oci://harbor.local/helm-chart/tempo \
  --version 1.10.1 \
  -n monitoring \
  -f values.yaml
