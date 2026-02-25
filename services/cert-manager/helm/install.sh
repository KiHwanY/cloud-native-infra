#!/bin/bash

helm repo add jetstack https://charts.jetstack.io
helm repo update

helm upgrade --install cert-manager jetstack/cert-manager \   # cert-manager 릴리즈를 설치(없으면) 또는 업그레이드
  --namespace cert-manager \                                   # cert-manager 네임스페이스에 배포
  --create-namespace \                                          # 네임스페이스가 없으면 자동 생성
  --version v1.14.4 \                                           # cert-manager 차트 버전을 v1.14.4로 지정
  --set installCRDs=true                                        # cert-manager에서 사용하는 CRD를 함께 설치