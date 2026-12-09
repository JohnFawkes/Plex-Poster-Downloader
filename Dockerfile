# Use an official lightweight Python image
FROM python:3.15-slim

# Set the working directory
WORKDIR /app

COPY requirements.txt .

# Upgrade pip first
RUN pip install --upgrade pip

# Install dependencies directly to keep the image small.
# wheel and jaraco.context are upgraded to the latest available releases to
# address CVEs flagged by Trivy (privilege escalation and path-traversal).
# They are installed before Flask/PlexAPI so pip resolves their transitive
# dependency slots to the newer, patched versions.
# gosu is used by the entrypoint to drop from root to appuser after fixing
# bind-mount permissions on /app/config.
# Remove build-only pip and its vendored libraries from the runtime image.
# apt-get upgrade pulls Debian security fixes for OS packages that ship in the
# base image (e.g. libzstd1, and login/passwd from shadow) so they don't wait
# on an upstream python image rebuild.
RUN apt-get update && apt-get upgrade -y --no-install-recommends \
    && apt-get install -y --no-install-recommends gosu \
    && rm -rf /var/lib/apt/lists/* \
    && pip install --no-cache-dir "wheel>=0.46.2" "jaraco.context>=6.1.0" \
    && pip install --no-cache-dir -r requirements.txt \
    && pip check \
    && pip uninstall --yes pip

# Copy the application and entrypoint
COPY plex_poster_downloader.py artwork_common.py artwork_providers.py anime_providers.py ./
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN chmod +x /usr/local/bin/docker-entrypoint.sh

# Bind to all interfaces inside the container so Docker port mapping works.
# Debug mode is off by default; set FLASK_DEBUG=1 only in development.
ENV FLASK_RUN_HOST=0.0.0.0
ENV FLASK_DEBUG=0
ENV DATA_DIR=/app/config

# Run as a non-root user to limit the blast radius if the app is compromised.
# The entrypoint runs as root only long enough to fix /app/config permissions,
# then drops to appuser via gosu.
RUN addgroup --system appgroup && adduser --system --ingroup appgroup appuser \
    && chown -R appuser:appgroup /app

# Expose the Flask port
EXPOSE 5000

# nosemgrep: missing-user-entrypoint
ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
# nosemgrep: missing-user
CMD ["python", "plex_poster_downloader.py"]
