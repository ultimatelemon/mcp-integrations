#!/bin/sh
# GARMIN_BASIC_AUTH is htpasswd style: user:bcrypt-hash.
set -e
GARMIN_AUTH_USER="${GARMIN_BASIC_AUTH%%:*}"
GARMIN_AUTH_HASH="${GARMIN_BASIC_AUTH#*:}"
export GARMIN_AUTH_USER GARMIN_AUTH_HASH
exec caddy run --config /etc/caddy/Caddyfile --adapter caddyfile
