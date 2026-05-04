#!/bin/bash

LEADER_IP="10.186.0.2"
ZONE="europe-central2-a"
OUTPUT_DIR="/home/akimovmikhailo"

echo "=== PARCS Convolution Runner ==="
echo ""

# Вибір фільтру
echo "Оберіть фільтр:"
echo "1) blur     - розмиття"
echo "2) sharpen  - різкість"
echo "3) gaussian - гауссове розмиття"
read -p "Ваш вибір (1/2/3): " choice

case $choice in
  1) FILTER="blur" ;;
  2) FILTER="sharpen" ;;
  3) FILTER="gaussian" ;;
  *) echo "Невірний вибір"; exit 1 ;;
esac

# Вибір кількості воркерів
read -p "Кількість воркерів (1-4) [4]: " workers
WORKERS=${workers:-4}

OUTPUT_FILE="output_${FILTER}.jpg"

echo ""
echo "Запускаємо: фільтр=$FILTER, воркерів=$WORKERS"
echo ""

# Підключитись до лідера і запустити
gcloud compute ssh leader --zone=$ZONE --command="
  docker service rm convolution-runner 2>/dev/null || true
  sleep 2
  docker service create \
    --name convolution-runner \
    --network parcs \
    --constraint 'node.hostname == leader' \
    --env LEADER_URL=tcp://${LEADER_IP}:4321 \
    --env DOCKER_API_VERSION=1.40 \
    --env FILTER=${FILTER} \
    --env WORKERS=${WORKERS} \
    --env IMAGE_PATH=/app/input.jpg \
    --env OUTPUT_PATH=${OUTPUT_DIR}/${OUTPUT_FILE} \
    --mount type=bind,source=${OUTPUT_DIR},target=${OUTPUT_DIR} \
    ttl.sh/parcs-convolution-runner:1h
  echo 'Чекаємо завершення...'
  while ! docker service logs convolution-runner 2>&1 | grep -q 'Saved to'; do
    sleep 2
  done
  echo 'Готово!'
"

echo ""
echo "Завантажуємо результат..."
gcloud compute scp leader:${OUTPUT_DIR}/${OUTPUT_FILE} ~/${OUTPUT_FILE} --zone=$ZONE

echo "Скачуємо на ПК..."
cloudshell download ~/${OUTPUT_FILE}

echo ""
echo "✅ Готово! Файл: ${OUTPUT_FILE}"
