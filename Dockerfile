# ==============================
# Build Stage - For installing dependencies and compiling assets
# ==============================
FROM php:8.2-fpm-alpine AS builder

# Install system dependencies
RUN apk add --no-cache \
    git curl libpng-dev libxml2-dev libzip-dev \
    zip unzip nodejs npm oniguruma-dev

# Install PHP extensions
RUN docker-php-ext-install pdo pdo_mysql mbstring exif pcntl bcmath gd zip

# Install Composer
COPY --from=composer:latest /usr/bin/composer /usr/bin/composer

# Set working directory
WORKDIR /var/www/html

# [FIX] Install dependencies WITHOUT running scripts first
COPY composer.json composer.lock ./
RUN composer install --prefer-dist --no-interaction --no-progress --no-scripts --no-autoloader

# Copy package files
COPY package*.json ./
RUN npm install

# Now, copy all application code
COPY . .

# [FIX] Now that 'artisan' exists, run the scripts
RUN composer dump-autoload --optimize

# Build frontend assets
RUN npm run build

# Remove development dependencies
RUN npm prune --production

# ==============================
# Production Stage - Nginx + PHP-FPM + Supervisord
# ==============================
FROM nginx:alpine AS production

# Install Supervisor and PHP-FPM
RUN apk add --no-cache supervisor php82-fpm php82-pdo php82-pdo_mysql \
    php82-mbstring php82-xml php82-openssl php82-tokenizer php82-session \
    php82-fileinfo php82-zip php82-gd php82-dom php82-bcmath

# Copy application code from the builder stage
COPY --from=builder /var/www/html /var/www/html

# Copy Nginx config from the builder stage's source files
COPY --from=builder /var/www/html/docker/nginx/default.conf /etc/nginx/conf.d/default.conf

# Copy Supervisor config from the builder stage's source files
COPY --from=builder /var/www/html/supervisord.conf /etc/supervisor/conf.d/supervisord.conf

# Set Permissions
RUN chown -R nginx:nginx /var/www/html \
    && chmod -R 775 /var/www/html/storage \
    && chmod -R 775 /var/www/html/bootstrap/cache

WORKDIR /var/www/html

EXPOSE 80

# Use supervisord to run Nginx and PHP-FPM
CMD ["/usr/bin/supervisord", "-c", "/etc/supervisor/conf.d/supervisord.conf"]