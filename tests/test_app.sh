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

APP_HOST="${APP_HOST:-127.0.0.1}"
APP_PORT="${APP_PORT:-2424}"
BASE_URL="http://${APP_HOST}:${APP_PORT}"

CONTAINER_NAME="prebid-cache-redis-1"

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

assert_contains() {
  local description="$1"
  local needle="$2"
  local haystack="$3"
  if [[ "$haystack" == *"$needle"* ]]; then
    echo "  [PASS] $description"
    ((++PASS))
  else
    echo "  [FAIL] $description"
    echo "         expected to contain: '$needle'"
    echo "         actual:              '$haystack'"
    ((++FAIL))
  fi
}

# ---------------------------------------------------------------------------
echo "==> Preflight: checking app is reachable at ${BASE_URL}..."
if ! curl -s -o /dev/null --max-time 3 "${BASE_URL}/"; then
  echo "ERROR: app is not reachable at ${BASE_URL}." >&2
  echo "       Start it first with: go build . && ./prebid-cache" >&2
  exit 1
fi
echo "    OK."
echo ""

# ---------------------------------------------------------------------------
echo "==> Flushing Redis DB ${REDIS_DB} to ensure deterministic run..."
run_redis FLUSHDB > /dev/null
echo "    Done."
echo ""

# ---------------------------------------------------------------------------
echo "==> Test: GET /cache?uuid=<non-existing> → 404"
http_code=$(curl -s -o /dev/null -w "%{http_code}" \
  "${BASE_URL}/cache?uuid=00000000-0000-0000-0000-000000000000")
assert_eq "GET non-existing uuid returns 404" "404" "$http_code"
echo ""

# ---------------------------------------------------------------------------
echo "==> Test: POST /cache with XML + JSON puts"
post_body='{
  "puts": [
    {
      "type": "xml",
      "ttlseconds": 60,
      "value": "<tag>Your XML content goes here.</tag>"
    },
    {
      "type": "json",
      "ttlseconds": 300,
      "value": [1, true, "JSON value of any type can go here."]
    }
  ]
}'

post_response=$(curl -s -w "\n%{http_code}" \
  -X POST "${BASE_URL}/cache" \
  -H "Content-Type: application/json" \
  -d "$post_body")

post_http_code=$(echo "$post_response" | tail -n1)
post_body_response=$(echo "$post_response" | head -n -1)

assert_eq "POST /cache returns 200" "200" "$post_http_code"
assert_contains "POST response contains 'responses'" "responses" "$post_body_response"

# Extract the two UUIDs from the response JSON
# Response format: {"responses":[{"uuid":"..."},{"uuid":"..."}]}
UUID1=$(echo "$post_body_response" | grep -o '"uuid":"[^"]*"' | sed 's/"uuid":"//;s/"//' | sed -n '1p')
UUID2=$(echo "$post_body_response" | grep -o '"uuid":"[^"]*"' | sed 's/"uuid":"//;s/"//' | sed -n '2p')

echo ""
echo "    UUID1: $UUID1"
echo "    UUID2: $UUID2"
echo ""

# ---------------------------------------------------------------------------
echo "==> Test: GET /cache?uuid=<uuid1> → 200"
http_code1=$(curl -s -o /dev/null -w "%{http_code}" "${BASE_URL}/cache?uuid=${UUID1}")
assert_eq "GET uuid1 (XML) returns 200" "200" "$http_code1"

echo ""
echo "==> Test: GET /cache?uuid=<uuid2> → 200"
http_code2=$(curl -s -o /dev/null -w "%{http_code}" "${BASE_URL}/cache?uuid=${UUID2}")
assert_eq "GET uuid2 (JSON) returns 200" "200" "$http_code2"

echo ""
echo "==> Test: GET /cache?uuid=<random-uuid> → 404"
http_code_rand=$(curl -s -o /dev/null -w "%{http_code}" \
  "${BASE_URL}/cache?uuid=deadbeef-dead-beef-dead-beefdeadbeef")
assert_eq "GET random uuid returns 404" "404" "$http_code_rand"

# ---------------------------------------------------------------------------
echo ""
echo "================================"
echo "Results: ${PASS} passed, ${FAIL} failed"
echo "================================"

if [[ $FAIL -gt 0 ]]; then
  exit 1
fi
