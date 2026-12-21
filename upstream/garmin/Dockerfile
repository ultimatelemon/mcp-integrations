# syntax=docker/dockerfile:1
# Taxuspt/garmin_mcp publishes no image, so it is built here from a pinned commit.
FROM ghcr.io/astral-sh/uv:0.14.0 AS uv

FROM python:3.12-slim
COPY --from=uv /uv /usr/local/bin/uv
ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    UV_SYSTEM_PYTHON=1
ADD https://github.com/Taxuspt/garmin_mcp.git#a2ca5fcac34524b83814fe2fcf3d479f8a75983f /src
RUN uv pip install --no-cache /src
COPY --chmod=755 entrypoint.sh /usr/local/bin/garmin-entrypoint
ENV HOME=/tmp \
    GARMINTOKENS=/tmp/garminconnect \
    GARMIN_MCP_TRANSPORT=streamable-http \
    GARMIN_MCP_HOST=0.0.0.0 \
    GARMIN_MCP_PORT=8000 \
    GARMIN_TOOL_PROFILE=health,activities,training,workouts
USER 1000
EXPOSE 8000
ENTRYPOINT ["garmin-entrypoint"]
