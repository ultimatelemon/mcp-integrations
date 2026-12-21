#!/bin/sh
# The token directory is empty on every start; GARMIN_TOKEN_B64 is a gzipped tar
# of the directory that garmin-mcp-auth wrote.
set -e
mkdir -p "$GARMINTOKENS"
chmod 700 "$GARMINTOKENS"
if [ -z "$(ls -A "$GARMINTOKENS")" ] && [ -n "$GARMIN_TOKEN_B64" ]; then
  echo "$GARMIN_TOKEN_B64" | base64 -d | tar -xz -C "$GARMINTOKENS"
fi
exec garmin-mcp
