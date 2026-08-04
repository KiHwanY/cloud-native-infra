#!/usr/bin/env bash

set -euo pipefail

SOURCE_IMAGE="docker.elastic.co/logstash/logstash-oss:9.4.2"
TARGET_IMAGE="harbor.local/library/logstash/logstash-oss:9.4.2"

docker login harbor.local
docker pull "${SOURCE_IMAGE}"
docker tag "${SOURCE_IMAGE}" "${TARGET_IMAGE}"
docker push "${TARGET_IMAGE}"

echo "Mirrored ${TARGET_IMAGE}"
