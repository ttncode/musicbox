#!/bin/sh
set -e

if [ ! -f storage/oauth-private.key ]; then
    php artisan passport:keys --force
fi

php artisan migrate --force

exec "$@"
