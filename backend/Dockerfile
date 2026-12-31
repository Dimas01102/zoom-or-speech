FROM php:8.3-apache

RUN apt-get update && apt-get install -y --no-install-recommends \
        git unzip libpq-dev libicu-dev libzip-dev libpng-dev libjpeg-dev libfreetype6-dev \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j"$(nproc)" pdo_pgsql pgsql intl zip gd bcmath opcache \
    && rm -rf /var/lib/apt/lists/*

RUN apt-get update && apt-get install -y --no-install-recommends $PHPIZE_DEPS zlib1g-dev \
    && MAKEFLAGS="-j2" pecl install grpc \
    && docker-php-ext-enable grpc \
    && rm -rf /var/lib/apt/lists/* /tmp/pear

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

WORKDIR /var/www/html

COPY composer.json composer.lock* ./
RUN composer install --no-dev --no-scripts --no-autoloader --prefer-dist --no-interaction

COPY . .
RUN composer dump-autoload --optimize --no-scripts --no-dev \
    && mkdir -p storage/framework/cache/data storage/framework/sessions storage/framework/views storage/logs bootstrap/cache \
    && php artisan package:discover --ansi \
    && php artisan filament:upgrade \
    && chown -R www-data:www-data storage bootstrap/cache

# Document root ke folder public
RUN sed -i 's!/var/www/html!/var/www/html/public!g' /etc/apache2/sites-available/000-default.conf \
    && a2enmod rewrite

# Agar Apache bisa membaca Secret File Render (grup 1000)
RUN groupadd -f -g 1000 render && usermod -aG 1000 www-data

EXPOSE 10000

# Buat firebase.json dari environment variable, lalu jalankan Apache
CMD if [ -n "$FIREBASE_JSON_BASE64" ]; then \
      mkdir -p /etc/secrets \
      && echo "$FIREBASE_JSON_BASE64" | base64 -d > /etc/secrets/firebase.json \
      && chgrp www-data /etc/secrets/firebase.json \
      && chmod 640 /etc/secrets/firebase.json; \
    fi \
    && sed -i "s/Listen 80/Listen ${PORT:-10000}/" /etc/apache2/ports.conf \
    && sed -i "s/:80>/:${PORT:-10000}>/" /etc/apache2/sites-available/000-default.conf \
    && apache2-foreground