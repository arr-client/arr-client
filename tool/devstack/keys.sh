#!/usr/bin/env bash
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

compose() {
    docker compose -f "$here/compose.yaml" --profile best-effort --profile qbittorrent-4 "$@"
}

inside() {
    compose exec -T "$@" 2>/dev/null </dev/null || true
}

row() {
    printf '%-26s %s\n' "$1" "${2:-not available (not running, or not ready yet)}"
}

xml_key() {
    inside "$1" cat /config/config.xml | sed -n 's:.*<ApiKey>\(.*\)</ApiKey>.*:\1:p'
}

settings_key() {
    inside "$1" node -e 'console.log(require("/app/config/settings.json").main.apiKey)'
}

for service in sonarr radarr lidarr readarr prowlarr; do
    row "$service API key" "$(xml_key "$service")"
done
row "bazarr API key" "$(inside bazarr cat /config/config/config.yaml |
    sed -n '/^auth:/,/^[a-z]/s/^ *apikey: *//p' | tr -d "'\"")"
row "seerr API key" "$(settings_key seerr)"

config=$(inside qbittorrent cat /config/qBittorrent/qBittorrent.conf)
webui=$(sed -n '/^\[WebUI\]/,/^$/p' <<<"$config")

if [ -z "$config" ]; then
    password="not available (not running, or not ready yet)"
elif grep -q '^Password_PBKDF2=' <<<"$webui"; then
    password="the one you set in the web UI"
else
    password=$(compose logs qbittorrent 2>&1 |
        sed -n 's/.*temporary password is provided for this session: *\([[:alnum:]]*\).*/\1/p' |
        tail -n 1) || true
fi
row "qbittorrent user name" "admin"
row "qbittorrent password" "$password"
api_key=$(sed -n 's/^APIKey=//p' <<<"$webui")
no_key="none yet (create one in the web UI under Options, WebUI)"
[ -n "$config" ] || no_key=""
row "qbittorrent API key" "${api_key:-$no_key}"

if [ -n "$(inside qbittorrent-4 cat /config/qBittorrent/qBittorrent.conf)" ]; then
    row "qbittorrent-4 user name" "admin"
    row "qbittorrent-4 password" "adminadmin (the default of 4.4; unless you changed it)"
fi

key=$(xml_key bookshelf)
[ -z "$key" ] || row "bookshelf API key" "$key"
for service in overseerr jellyseerr; do
    key=$(settings_key "$service")
    [ -z "$key" ] || row "$service API key" "$key"
done

row "https-proxy certificate" \
    "$(inside https-proxy openssl x509 -in /certs/server.crt -noout -fingerprint -sha256 |
        sed 's/.*=/SHA-256 /')"
