#!/usr/bin/env bash
set -u

TARGET_URL="${1:-https://127.0.0.1}"
TIMEOUT=5

HTTP_CODE=$(curl -k -s -o /dev/null -w "%{http_code}" --max-time "${TIMEOUT}" "${TARGET_URL}" || echo "000")

if [[ "${HTTP_CODE}" == "200" ]]; then
    echo "OK: ${TARGET_URL} вернул HTTP ${HTTP_CODE}"
    exit 0
else
    echo "FAIL: ${TARGET_URL} вернул HTTP ${HTTP_CODE}" >&2
    exit 1
fi
