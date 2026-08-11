# syntax=docker/dockerfile:1

# ---- PHP dependencies ----
FROM php:8.3-cli-alpine AS vendor
RUN apk add --no-cache git unzip libzip-dev \
    && docker-php-ext-install pdo_mysql bcmath pcntl zip
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer
WORKDIR /app
COPY composer.json composer.lock ./
RUN composer install --no-dev --no-scripts --no-autoloader --prefer-dist
COPY . .
RUN composer install --no-dev --no-scripts --optimize-autoloader

# ---- Frontend assets ----
FROM node:20-alpine AS frontend
WORKDIR /app
COPY package.json yarn.lock ./
RUN yarn install
COPY . .
RUN yarn build

# ---- PHP runtime base ----
FROM php:8.3-fpm-alpine AS base
RUN apk add --no-cache libzip-dev \
    && docker-php-ext-install pdo_mysql bcmath pcntl zip \
    && apk del libzip-dev
WORKDIR /var/www/html
COPY docker/php/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh
ENTRYPOINT ["entrypoint.sh"]
CMD ["php-fpm"]

# ---- Development target ----
FROM base AS dev
COPY --from=vendor /usr/bin/composer /usr/bin/composer
COPY . .
COPY --from=vendor /app/vendor ./vendor

# ---- Production target ----
FROM base AS prod
COPY . .
COPY --from=vendor /app/vendor ./vendor
COPY --from=frontend /app/public/build ./public/build
RUN chown -R www-data:www-data storage bootstrap/cache

# ---- Nginx (serves prod static assets, proxies PHP to the app service) ----
FROM nginx:alpine AS nginx
COPY docker/nginx/default.conf /etc/nginx/conf.d/default.conf
COPY --from=frontend /app/public /var/www/html/public
