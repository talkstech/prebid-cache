#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env.test"

if [[ ! -f "$ENV_FILE" ]]; then
  echo "ERROR: env file not found: $ENV_FILE" >&2
  exit 1
fi

# Load env variables
set -o allexport
# shellcheck source=/dev/null
source "$ENV_FILE"
set +o allexport

CONTAINER_NAME="prebid-cache-redis-1"
REDIS_CLI="docker exec $CONTAINER_NAME redis-cli -p 6379 -u \"redis://${REDIS_USER}:${REDIS_DEFAULT_PWD}@127.0.0.1:${REDIS_PORT}/6379\""

run_redis() {
  docker exec "$CONTAINER_NAME" redis-cli \
    -p 6379 \
    --user "$REDIS_USER" \
    --pass "$REDIS_DEFAULT_PWD" \
    --no-auth-warning \
    -n "$REDIS_DB" \
    "$@"
}

PASS=0
FAIL=0

assert_eq() {
  local description="$1"
  local expected="$2"
  local actual="$3"
  if [[ "$actual" == "$expected" ]]; then
    echo "  [PASS] $description"
    ((++PASS))
  else
    echo "  [FAIL] $description"
    echo "         expected: '$expected'"
    echo "         actual:   '$actual'"
    ((++FAIL))
  fi
}

echo "==> Flushing DB ${REDIS_DB} to ensure deterministic run..."
run_redis FLUSHDB > /dev/null
echo "    Done."
echo ""

# --- Test 1: GET non-existing key ---
echo "==> Test: GET non-existing key"
result=$(run_redis GET "non-existing-key")
assert_eq "GET missing key returns empty" "" "$result"

# --- Test 2: SET then GET ---
echo ""
echo "==> Test: SET key and GET"
TEST_KEY="test:key:1"
TEST_VALUE="hello-prebid"

set_result=$(run_redis SET "$TEST_KEY" "$TEST_VALUE")
assert_eq "SET returns OK" "OK" "$set_result"

get_result=$(run_redis GET "$TEST_KEY")
assert_eq "GET returns the stored value" "$TEST_VALUE" "$get_result"

# --- Summary ---
echo ""
echo "================================"
echo "Results: ${PASS} passed, ${FAIL} failed"
echo "================================"

if [[ $FAIL -gt 0 ]]; then
  exit 1
fi
