#!/bin/bash

LEADER_IP="10.186.0.2"
ZONE="europe-central2-a"
OUTPUT_DIR="/home/akimovmikhailo"
FILTER=${1:-blur}

echo "=== Benchmark: фільтр=$FILTER ==="
echo "Workers | Time (s)"
echo "--------|----------"

for WORKERS in 1 2 3 4; do
  gcloud compute ssh leader --zone=$ZONE --command="
    docker service rm convolution-runner 2>/dev/null || true
    sleep 3
    docker service create \
      --name convolution-runner \
      --network parcs \
      --constraint 'node.hostname == leader' \
      --env LEADER_URL=tcp://${LEADER_IP}:4321 \
      --env DOCKER_API_VERSION=1.40 \
      --env FILTER=${FILTER} \
      --env WORKERS=${WORKERS} \
      --env IMAGE_PATH=/app/input.jpg \
      --env OUTPUT_PATH=${OUTPUT_DIR}/output_${FILTER}_w${WORKERS}.jpg \
      --mount type=bind,source=${OUTPUT_DIR},target=${OUTPUT_DIR} \
      --restart-condition none \
      ttl.sh/parcs-convolution-runner:1h > /dev/null 2>&1
    while ! docker service logs convolution-runner 2>&1 | grep -q 'Bye!'; do
      sleep 1
    done
    TIME=\$(docker service logs convolution-runner 2>&1 | grep 'Receiving results: finished' | grep -oP '[0-9]+\.[0-9]+s')
    SEND=\$(docker service logs convolution-runner 2>&1 | grep 'Sending chunks: finished' | grep -oP '[0-9]+\.[0-9]+s')
    SAVE=\$(docker service logs convolution-runner 2>&1 | grep 'Saving: finished' | grep -oP '[0-9]+\.[0-9]+s')
    echo 'RESULT: workers=${WORKERS} send='\$SEND' recv='\$TIME' save='\$SAVE
  " 2>/dev/null | grep "RESULT:"
done

echo ""
echo "Готово!"
