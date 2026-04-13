#!/usr/bin/env bash
# ============================================================
# Health Check Script
#
# Verifies both stable and canary instances, reports version
# and error metrics. Used by CI and manual verification.
#
# Usage:
#   ./scripts/health-check.sh
# ============================================================

set -euo pipefail

STABLE_HOST="${STABLE_HOST:-http://localhost:8080}"
CANARY_HOST="${CANARY_HOST:-http://localhost:8081}"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }

check_instance() {
    local name=$1
    local host=$2

    log "--- ${name} (${host}) ---"

    if ! curl -sf "${host}/actuator/health" > /dev/null 2>&1; then
        log "  Health: DOWN"
        return 1
    fi

    log "  Health: UP"

    local version
    version=$(curl -sf "${host}/v1/version" 2>/dev/null || echo '{}')
    log "  Version: ${version}"

    local metrics
    metrics=$(curl -sf "${host}/v1/metrics/canary" 2>/dev/null || echo '{}')
    log "  Metrics: ${metrics}"

    return 0
}

log "=========================================="
log "  Canary Deployment Health Report"
log "=========================================="

STABLE_OK=true
CANARY_OK=true

check_instance "STABLE" "$STABLE_HOST" || STABLE_OK=false
echo
check_instance "CANARY" "$CANARY_HOST" || CANARY_OK=false

echo
log "=========================================="
if [ "$STABLE_OK" = true ] && [ "$CANARY_OK" = true ]; then
    log "  Result: ALL HEALTHY"
    exit 0
elif [ "$STABLE_OK" = true ]; then
    log "  Result: STABLE OK, CANARY DOWN"
    exit 1
else
    log "  Result: DEGRADED"
    exit 1
fi
