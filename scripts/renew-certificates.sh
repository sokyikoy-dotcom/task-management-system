#!/bin/sh
set -eu

project_dir=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
cd "$project_dir"

docker compose --profile certbot run --rm certbot renew --webroot -w /var/www/certbot
docker compose exec -T nginx nginx -s reload
