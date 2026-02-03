#!/usr/bin/env bash

set -euo pipefail

set -a
source .env
set +a

DOCKER_IMAGE_FILENAME=ezbookkeeping-local.tar

echo "Preparing for deployment - building new docker image..."

CURRENT_DIR=$(pwd)
cd ../ezbookkeeping
# ./build.sh docker --platform linux/arm/v8

echo "New docker image built"

cd ${CURRENT_DIR}

IMAGE_TAG=$(docker images ezbookkeeping --format "{{.Tag}}" | head -n 1)

echo "Saving docker image..."
docker save -o ${DOCKER_IMAGE_FILENAME} ezbookkeeping:${IMAGE_TAG}
echo "Docker image saved."

# Prepare directories. This is a one-time setup step
ssh ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST} mkdir -p ${DEPLOYMENT_TARGET_DIR}

ssh ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST} sudo mkdir -p /var/lib/ezbookkeeping/data
ssh ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST} sudo chown 1000:1000 /var/lib/ezbookkeeping/data
ssh ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST} sudo mkdir -p /var/lib/ezbookkeeping/storage
ssh ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST} sudo chown 1000:1000 /var/lib/ezbookkeeping/storage
ssh ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST} sudo mkdir -p /var/log/ezbookkeeping
ssh ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST} sudo chown 1000:1000 /var/log/ezbookkeeping

echo "Copying over docker image to target..."
scp ${DOCKER_IMAGE_FILENAME} ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST}:${DEPLOYMENT_TARGET_DIR}/.

echo "Unpacking image..."
ssh ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST} docker load -i ${DEPLOYMENT_TARGET_DIR}/${DOCKER_IMAGE_FILENAME}

ssh ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST} rm -f ${DEPLOYMENT_TARGET_DIR}/.env
ssh ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST} "echo 'IMAGE_TAG=${IMAGE_TAG}' >> ${DEPLOYMENT_TARGET_DIR}/.env"
EBK_SECRET_KEY=$(openssl rand -base64 64 | tr -dc 'a-zA-Z0-9!@#$%^&*' | head -c 64)
ssh ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST} "echo 'EBK_SECURITY_SECRET_KEY=${EBK_SECRET_KEY}' >> ${DEPLOYMENT_TARGET_DIR}/.env"

scp docker-compose.yml ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST}:${DEPLOYMENT_TARGET_DIR}/.

ssh ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST} "cd ${DEPLOYMENT_TARGET_DIR} && docker compose up --detach"
sleep 5
ssh ${DEPLOYMENT_TARGET_USER}@${DEPLOYMENT_TARGET_HOST} "docker compose logs"
