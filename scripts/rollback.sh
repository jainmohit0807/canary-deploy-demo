#!/usr/bin/env bash
# ============================================================
# Auto-Rollback Script
#
# Immediately routes 100% traffic back to the stable version
# and stops the canary container. Can be triggered manually
# or automatically by canary-deploy.sh on threshold breach.
#
# Usage:
#   ./scripts/rollback.sh
#
# Environment:
#   ERROR_THRESHOLD — triggers auto-rollback when exceeded
# ============================================================

set -euo pipefail

NGINX_CONF="./scripts/nginx.conf"
CANARY_HOST="${CANARY_HOST:-http://localhost:8081}"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] ROLLBACK: $*"; }

log "=========================================="
log "  INITIATING ROLLBACK"
log "=========================================="

# Step 1: Redirect all traffic to stable
log "Step 1: Routing 100% traffic to stable version..."

cat > "$NGINX_CONF" <<'NGINX_EOF'
events { worker_connections 1024; }

http {
    upstream backend {
        server app-stable:8080 weight=100;
        server app-canary:8080 weight=0 down;
    }

    server {
        listen 80;

        location / {
            proxy_pass http://backend;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        }

        location /nginx-health {
            return 200 'OK';
        }
    }
}
NGINX_EOF

docker exec canary-lb nginx -s reload 2>/dev/null || true
log "Traffic fully routed to stable"

# Step 2: Capture canary metrics for post-mortem
log "Step 2: Capturing canary metrics for post-mortem..."
METRICS=$(curl -sf "${CANARY_HOST}/v1/metrics/canary" 2>/dev/null || echo '{"error": "canary unreachable"}')
log "Final canary metrics: ${METRICS}"

# Step 3: Stop canary container
log "Step 3: Stopping canary container..."
docker stop canary-new 2>/dev/null || true

log "=========================================="
log "  ROLLBACK COMPLETE"
log "  Stable version restored to 100% traffic"
log "  Review metrics above for root cause"
log "=========================================="
