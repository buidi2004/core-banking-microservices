FROM php:8.3-apache AS builder
WORKDIR /app
RUN apt-get update && apt-get install -y --no-install-recommends unzip git curl \
    && docker-php-ext-install pdo_mysql \
    && curl -sS https://getcomposer.org/installer | php -- --install-dir=/usr/local/bin --filename=composer \
    && rm -rf /var/lib/apt/lists/*
COPY composer.json ./
RUN composer install --no-interaction --prefer-dist --no-progress
COPY . .
RUN ./vendor/bin/phpunit tests

FROM php:8.3-apache
WORKDIR /var/www/html
RUN docker-php-ext-install pdo_mysql \
    && a2enmod rewrite \
    && sed -ri -e 's!/var/www/html!/var/www/html/public!g' /etc/apache2/sites-available/*.conf \
    && sed -ri -e 's/Listen 80/Listen 8096/g' /etc/apache2/ports.conf \
    && sed -ri -e 's/:80>/:8096>/g' /etc/apache2/sites-available/*.conf \
    && sed -ri -e 's/AllowOverride None/AllowOverride All/g' /etc/apache2/apache2.conf \
    && printf '<IfModule mpm_prefork_module>\n\tStartServers 1\n\tMinSpareServers 1\n\tMaxSpareServers 2\n\tMaxRequestWorkers 8\n\tMaxConnectionsPerChild 500\n</IfModule>\n' > /etc/apache2/mods-available/mpm_prefork.conf
COPY --from=builder /app /var/www/html
RUN chown -R www-data:www-data /var/www/html
EXPOSE 8096
CMD ["apache2-foreground"]
