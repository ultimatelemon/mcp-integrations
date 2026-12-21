# Basic auth and the /garmin to /mcp rewrite in front of garmin-mcp, which has
# neither.
FROM caddy:2.11.9-alpine
COPY Caddyfile /etc/caddy/Caddyfile
COPY --chmod=755 gate-entrypoint.sh /usr/local/bin/garmin-gate
ENV XDG_CONFIG_HOME=/tmp \
    XDG_DATA_HOME=/tmp
USER 1000
EXPOSE 8080
ENTRYPOINT ["garmin-gate"]
