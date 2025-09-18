# Dockerfile multi-stage para desarrollo y producción de MyAAC

# Etapa de construcción de frontend
FROM node:20 AS frontend-build
WORKDIR /app
COPY package*.json ./
COPY npm-post-install.js ./
RUN npm install
COPY . .
RUN if [ -f package.json ]; then npm run build || true; fi

# Etapa de desarrollo
FROM php:8.1-apache AS dev
WORKDIR /var/www/html

# Instala dependencias del sistema
RUN apt-get update && apt-get install -y \
    git unzip libzip-dev libpng-dev libonig-dev libxml2-dev curl \
    && docker-php-ext-install pdo pdo_mysql xml gd

RUN a2enmod rewrite

# Suprime el warning de ServerName
RUN echo 'ServerName localhost' >> /etc/apache2/apache2.conf

# Copia solo tools/ext generado por el build de frontend
COPY --from=frontend-build /app/tools/ext /var/www/html/tools/ext
# Copia el resto del código fuente, excluyendo node_modules y tools/ext
COPY . /var/www/html

# Instala Composer
COPY --from=composer:2.7 /usr/bin/composer /usr/bin/composer
RUN composer install

RUN chown -R www-data:www-data /var/www/html

# Etapa de producción
FROM php:8.1-apache AS prod
WORKDIR /var/www/html

RUN apt-get update && apt-get install -y \
    libzip-dev libpng-dev libonig-dev libxml2-dev curl \
    && docker-php-ext-install pdo pdo_mysql xml gd

RUN a2enmod rewrite

# Suprime el warning de ServerName
RUN echo 'ServerName localhost' >> /etc/apache2/apache2.conf

COPY --from=frontend-build /app/tools/ext /var/www/html/tools/ext
COPY . /var/www/html

COPY --from=composer:2.7 /usr/bin/composer /usr/bin/composer
RUN composer install --no-dev --optimize-autoloader

RUN chown -R www-data:www-data /var/www/html

EXPOSE 80

CMD ["apache2-foreground"]
