#!/usr/bin/env bash

set -euo pipefail

export IMAGE="${1:?Image Docker manquante}"

STACK_NAME="ci-cd"
SERVICE_NAME="${STACK_NAME}_app"

cd "$(dirname "$0")"

echo "Telechargement de l'image : $IMAGE"
docker pull "$IMAGE"

echo "Deploiement de l'application"

docker stack deploy \
  --with-registry-auth \
  --detach=false \
  -c compose.yml \
  "$STACK_NAME"

# Attendre la fin de la surveillance
sleep 35

# Verifier la version deployee
ACTUAL_IMAGE=$(docker service inspect \
  --format '{{.Spec.TaskTemplate.ContainerSpec.Image}}' \
  "$SERVICE_NAME")

case "$ACTUAL_IMAGE" in
  "$IMAGE"|"$IMAGE"@sha256:*)
    ;;
  *)
    echo "Erreur : version incorrecte ou rollback effectue"
    exit 1
    ;;
esac

# Verifier le statut du deploiement
STATE=$(docker service inspect \
  --format '{{if .UpdateStatus}}{{.UpdateStatus.State}}{{end}}' \
  "$SERVICE_NAME")

case "$STATE" in
  ""|completed)
    ;;
  *)
    echo "Echec du deploiement : $STATE"
    exit 1
    ;;
esac

# Verifier les replicas
REPLICAS=$(docker service ls \
  --filter "name=$SERVICE_NAME" \
  --format '{{.Replicas}}')

test "$REPLICAS" = "3/3"

# Verifier que le site repond
curl -4 --noproxy '*' -fsS --connect-timeout 5 --max-time 10 --retry 2 --retry-connrefused http://127.0.0.1/ > /dev/null

docker stack services "$STACK_NAME"

echo "Deploiement termine avec succes"