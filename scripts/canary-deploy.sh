#!/usr/bin/env bash
# ============================================================
# Canary Deployment Script
#
# Progressive rollout: 10% → 50% → 100% with health gates.
# At each stage, the script checks canary error rate against
# the configured threshold before advancing.
#
# Usage:
#   ./scripts/canary-deploy.sh <new-version>
#
# Environment:
#   CANARY_HOST     — canary instance URL   (default: http://localhost:8081)
#   STABLE_HOST     — stable instance URL   (default: http://localhost:8080)
#   LB_HOST         — load balancer URL     (default: http://localhost:80)
#   ERROR_THRESHOLD — max error rate %      (default: 5)
#   SOAK_SECONDS    — wait time per stage   (default: 30)
# ============================================================

set -euo pipefail

VERSION="${1:?Usage: $0 <new-version>}"
CANARY_HOST="${CANARY_HOST:-http://localhost:8081}"
STABLE_HOST="${STABLE_HOST:-http://localhost:8080}"
LB_HOST="${LB_HOST:-http://localhost:80}"
ERROR_THRESHOLD="${ERROR_THRESHOLD:-5}"
SOAK_SECONDS="${SOAK_SECONDS:-30}"
NGINX_CONF="./scripts/nginx.conf"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }

check_health() {
    local host=$1
    local retries=10
    for i in $(seq 1 $retries); do
        if curl -sf "${host}/actuator/health" > /dev/null 2>&1; then
            return 0
        fi
        log "Waiting for ${host} to become healthy... (${i}/${retries})"
        sleep 3
    done
    return 1
}

get_error_rate() {
    local host=$1
    local json
    json=$(curl -sf "${host}/v1/metrics/canary" 2>/dev/null || echo '{}')
    echo "$json" | awk -F'"errorRatePercent":' '{print $2}' | awk -F'[,}]' '{print $1+0}'
}

update_traffic_split() {
    local canary_weight=$1
    local stable_weight=$((100 - canary_weight))

    cat > "$NGINX_CONF" <<NGINX_EOF
events { worker_connections 1024; }

http {
    upstream backend {
        server app-stable:8080 weight=${stable_weight};
        server app-canary:8080 weight=${canary_weight};
    }

    server {
        listen 80;

        location / {
            proxy_pass http://backend;
            proxy_set_header Host \$host;
            proxy_set_header X-Real-IP \$remote_addr;
            proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        }

        location /nginx-health {
            return 200 'OK';
        }
    }
}
NGINX_EOF

    docker exec canary-lb nginx -s reload 2>/dev/null || true
    log "Traffic split updated: stable=${stable_weight}% canary=${canary_weight}%"
}

gate_check() {
    local stage=$1
    local canary_weight=$2

    log "=== Stage: ${stage} (canary ${canary_weight}%) ==="
    log "Soaking for ${SOAK_SECONDS}s..."
    sleep "$SOAK_SECONDS"

    local error_rate
    error_rate=$(get_error_rate "$CANARY_HOST")
    log "Canary error rate: ${error_rate}% (threshold: ${ERROR_THRESHOLD}%)"

    if awk "BEGIN {exit !(${error_rate} > ${ERROR_THRESHOLD})}"; then
        log "ERROR: Canary error rate ${error_rate}% exceeds threshold ${ERROR_THRESHOLD}%"
        log "ROLLING BACK..."
        ./scripts/rollback.sh
        exit 1
    fi

    log "Gate PASSED: error rate ${error_rate}% is within threshold"
}

# ============================================================
# Main deployment flow
# ============================================================

log "Starting canary deployment of version ${VERSION}"

log "Step 1: Verifying canary instance health..."
if ! check_health "$CANARY_HOST"; then
    log "FATAL: Canary instance at ${CANARY_HOST} is not healthy"
    exit 1
fi

log "Step 2: Verifying stable instance health..."
if ! check_health "$STABLE_HOST"; then
    log "FATAL: Stable instance at ${STABLE_HOST} is not healthy"
    exit 1
fi

# Stage 1: 10% canary traffic
update_traffic_split 10
gate_check "Stage 1" 10

# Stage 2: 50% canary traffic
update_traffic_split 50
gate_check "Stage 2" 50

# Stage 3: 100% canary traffic (full promotion)
update_traffic_split 100
gate_check "Stage 3" 100

log "=========================================="
log "  CANARY DEPLOYMENT SUCCESSFUL"
log "  Version ${VERSION} fully promoted"
log "=========================================="
