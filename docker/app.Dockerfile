# Local development image for the Laravel API and Filament admin panel.
# Not for production: the live server is cPanel (see docs/deploy-cpanel.md).
FROM php:8.4-cli

COPY --from=mlocati/php-extension-installer:2 /usr/bin/install-php-extensions /usr/local/bin/
RUN install-php-extensions pdo_mysql intl zip bcmath gd exif pcntl opcache \
 && apt-get update && apt-get install -y --no-install-recommends git unzip default-mysql-client \
 && rm -rf /var/lib/apt/lists/*
COPY --from=composer:2 /usr/bin/composer /usr/local/bin/composer
COPY docker/php.ini /usr/local/etc/php/conf.d/zz-dugsisare.ini
COPY docker/entrypoint.sh /usr/local/bin/dugsi-entrypoint
RUN chmod 755 /usr/local/bin/dugsi-entrypoint

WORKDIR /var/www/html
EXPOSE 8000
ENTRYPOINT ["dugsi-entrypoint"]
