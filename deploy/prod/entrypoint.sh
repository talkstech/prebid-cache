#!/bin/sh
set -eu

: "${REDIS_MAXMEMORY:=1024mb}"
: "${REDIS_MAXMEMORY_POLICY:=allkeys-lfu}"
: "${REDIS_ACL_FILE:=/etc/redis/users.acl}"
: "${REDIS_DEFAULT_PWD:?REDIS_DEFAULT_PWD is required}"

# Write Redis ACL file at runtime so the password never ends up baked into the image
cat > "$REDIS_ACL_FILE" <<EOF
user default on >${REDIS_DEFAULT_PWD} ~* &* +@all
EOF

# Export so supervisord can interpolate them in the redis command
export REDIS_MAXMEMORY
export REDIS_MAXMEMORY_POLICY
export REDIS_ACL_FILE

exec supervisord -c /etc/supervisord.conf
