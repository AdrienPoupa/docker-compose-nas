#!/bin/sh
# Restart qBittorrent once after the VPN tunnel recovers.
# Watching the recovery (not the failure) avoids restarting into a dead tunnel
set -eu

state_file=/state/vpn-health
last_restart_file=/state/last-restart
interval="${WATCHDOG_INTERVAL:-30}"
cooldown="${WATCHDOG_COOLDOWN:-900}"

log() {
    echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) $*"
}

previous=$(cat "$state_file" 2>/dev/null || echo unknown)

while true; do
    status=$(docker inspect -f '{{.State.Health.Status}}' vpn 2>/dev/null || echo unknown)

    if [ "$status" != "$previous" ]; then
        log "vpn: $previous -> $status"

        if [ "$previous" = unhealthy ] && [ "$status" = healthy ]; then
            now=$(date +%s)
            last_restart=$(cat "$last_restart_file" 2>/dev/null || echo 0)

            if [ $((now - last_restart)) -ge "$cooldown" ]; then
                log "VPN recovered; restarting qbittorrent"
                docker restart qbittorrent
                echo "$now" > "$last_restart_file"
            else
                log "VPN recovered; skipping restart (cooldown active)"
            fi
        fi

        printf '%s' "$status" > "$state_file"
        previous=$status
    fi

    sleep "$interval"
done
