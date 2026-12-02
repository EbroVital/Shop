# Étape 1 : compiler les assets (Vite + Tailwind)
FROM node:22 AS frontend
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build

# Étape 2 : l'application PHP
FROM php:8.3-cli

RUN apt-get update && apt-get install -y --no-install-recommends \
        git unzip libzip-dev libicu-dev libpng-dev libjpeg-dev libfreetype6-dev \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install pdo pdo_mysql bcmath intl gd zip \
    && rm -rf /var/lib/apt/lists/*

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

WORKDIR /app

# Dépendances PHP d'abord, pour profiter du cache Docker
COPY composer.json composer.lock ./
RUN composer install --no-dev --optimize-autoloader --no-interaction

# Code source, puis assets compilés à l'étape 1
COPY . .
COPY --from=frontend /app/public/build ./public/build

# Cache des routes et des vues, sans dépendre des variables d'environnement
RUN php artisan route:cache && php artisan view:cache

# Au démarrage : lien du stockage, cache de config, migrations, serveur
CMD php artisan storage:link || true && php artisan config:cache && php artisan migrate --force && php artisan serve --host=0.0.0.0 --port=${PORT:-10000}
