FROM redis:7.4-alpine

LABEL maintainer="devs@pubtech.ai"

COPY docker/redis/redis.conf /usr/local/etc/redis/redis.conf
COPY docker/redis/entrypoint.sh /usr/local/bin/redis-entrypoint.sh

RUN chmod +x /usr/local/bin/redis-entrypoint.sh

EXPOSE 6379

ENTRYPOINT ["/usr/local/bin/redis-entrypoint.sh"]