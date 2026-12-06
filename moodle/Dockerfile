# syntax=docker/dockerfile:1

# Use a PHP release that includes the October 2026 "PHP2Shell" fixes
# (8.4.27+ or 8.3.36+). Rebuild with --pull (make build) to get the newest patch.
ARG PHP_VERSION=8.4
FROM php:${PHP_VERSION}-apache

ARG MOODLE_BRANCH=MOODLE_503_STABLE

LABEL org.opencontainers.image.title="devops-lms-moodle" \
      org.opencontainers.image.description="Local Moodle for learning DevOps" \
      moodle.branch="${MOODLE_BRANCH}"

# --- PHP extensions and system packages Moodle needs -------------------------
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        curl unzip ghostscript \
        libfreetype6-dev libjpeg-dev libpng-dev \
        libicu-dev libzip-dev libxml2-dev libpq-dev; \
    docker-php-ext-configure gd --with-freetype --with-jpeg; \
    docker-php-ext-install -j"$(nproc)" gd intl zip soap exif pgsql; \
    if ! php -m | grep -qi 'opcache'; then docker-php-ext-install opcache; fi; \
    a2enmod rewrite headers; \
    rm -rf /var/lib/apt/lists/*

# --- Moodle source (pinned branch, shallow clone, no .git in the image) ------
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends git; \
    git clone --depth 1 --branch "${MOODLE_BRANCH}" https://github.com/moodle/moodle.git /var/www/html; \
    rm -rf /var/www/html/.git; \
    apt-get purge -y --auto-remove git; \
    rm -rf /var/lib/apt/lists/*

# --- Apache: serve /public when the Moodle version has one (5.1+) -----------
RUN set -eux; \
    docroot=/var/www/html; \
    if [ -d "${docroot}/public" ]; then docroot="${docroot}/public"; fi; \
    { \
      echo 'ServerName localhost'; \
      echo '<VirtualHost *:80>'; \
      echo "  DocumentRoot ${docroot}"; \
      echo "  <Directory ${docroot}>"; \
      echo '    Options -Indexes +FollowSymLinks'; \
      echo '    AllowOverride None'; \
      echo '    AcceptPathInfo On'; \
      echo '    Require all granted'; \
      if [ -f "${docroot}/r.php" ]; then echo '    FallbackResource /r.php'; fi; \
      echo '  </Directory>'; \
      echo '  ErrorLog ${APACHE_LOG_DIR}/error.log'; \
      echo '  CustomLog ${APACHE_LOG_DIR}/access.log combined'; \
      echo '</VirtualHost>'; \
    } > /etc/apache2/sites-available/000-default.conf

# --- Configuration -----------------------------------------------------------
COPY php.ini /usr/local/etc/php/conf.d/zz-moodle.ini
COPY config.php /var/www/html/config.php
COPY entrypoint.sh /usr/local/bin/entrypoint.sh

# Code is read-only for the web user; only moodledata is writable.
RUN set -eux; \
    chmod +x /usr/local/bin/entrypoint.sh; \
    chown -R root:root /var/www/html; \
    chmod -R a+rX,go-w /var/www/html; \
    mkdir -p /var/www/moodledata; \
    chown www-data:www-data /var/www/moodledata; \
    chmod 0770 /var/www/moodledata

WORKDIR /var/www/html

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["apache2-foreground"]
