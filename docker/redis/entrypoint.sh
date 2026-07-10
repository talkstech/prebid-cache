#!/bin/sh
set -eu

: "${REDIS_MAXMEMORY:=512mb}"
: "${REDIS_MAXMEMORY_POLICY:=allkeys-lfu}"
: "${REDIS_ACL_FILE:=/usr/local/etc/redis/users.acl}"
: "${REDIS_DEFAULT_PWD:?REDIS_DEFAULT_PWD is required}"

cat > "$REDIS_ACL_FILE" <<EOF
user default on >${REDIS_DEFAULT_PWD} ~* &* +@all
EOF

exec redis-server /usr/local/etc/redis/redis.conf \
  --aclfile "$REDIS_ACL_FILE" \
  --maxmemory "$REDIS_MAXMEMORY" \
  --maxmemory-policy "$REDIS_MAXMEMORY_POLICY" "$@"