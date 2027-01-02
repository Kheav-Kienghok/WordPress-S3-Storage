FROM composer:2 AS deps
WORKDIR /app
RUN composer init -n --name=local/wp-s3 \
 && composer config allow-plugins.composer/installers true \
 && composer config --json extra.installer-paths '{"plugins/{$name}/":["type:wordpress-plugin"]}' \
 && composer require composer/installers humanmade/s3-uploads:^3.0 --update-no-dev --ignore-platform-reqs

FROM wordpress:php8.3-apache AS web
COPY --from=deps /app/vendor /opt/s3/vendor
COPY --from=deps /app/plugins /opt/s3/plugins
COPY --from=deps --chown=www-data:www-data /app/plugins/s3-uploads /usr/src/wordpress/wp-content/plugins/s3-uploads

FROM wordpress:cli-php8.3 AS cli
COPY --from=deps /app/vendor /opt/s3/vendor
COPY --from=deps /app/plugins /opt/s3/plugins
