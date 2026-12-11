#!/usr/bin/env bash
# Application Health Checker
# Checks each URL and decides UP or DOWN from the HTTP status code.
#   UP   = status 200-399
#   DOWN = status 400+ , or no answer (timeout, refused, DNS error)
# Usage:    ./app_health_check.sh http://localhost:4499 https://wisecow.local
# Options:  INSECURE=1 (skip certificate check, needed for self-signed TLS)
#           TIMEOUT=5  (seconds to wait for each URL)
# Exit code: 0 if everything is UP, 1 if anything is DOWN

TIMEOUT=${TIMEOUT:-5}
LOG_FILE=${LOG_FILE:-./app_health.log}

if [ $# -eq 0 ]; then
  echo "Usage: $0 <url> [url...]"
  exit 2
fi

CURL_OPTS="-s -o /dev/null --max-time $TIMEOUT -w %{http_code}"
[ "${INSECURE:-0}" = "1" ] && CURL_OPTS="$CURL_OPTS -k"

EXIT_CODE=0
for url in "$@"; do
  code=$(curl $CURL_OPTS "$url")      # prints 000 when there is no answer

  if [ "$code" -ge 200 ] && [ "$code" -lt 400 ]; then
    status="UP"
  else
    status="DOWN"
    EXIT_CODE=1
  fi

  echo "$(date '+%F %T') $status $url (status code: $code)" | tee -a "$LOG_FILE"
done

exit $EXIT_CODE
