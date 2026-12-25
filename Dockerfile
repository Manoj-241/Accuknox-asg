# Wisecow: a bash web server that answers each request with a fortune quote told by cowsay.
FROM debian:trixie-slim

# fortune-mod, fortunes-min  quote generator and its quote database
# cowsay                     ASCII cow
# netcat-openbsd             provides `nc -lN`, which wisecow.sh uses to accept connections
# tini                       minimal init: forwards SIGTERM so the container stops promptly
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        fortune-mod fortunes-min cowsay netcat-openbsd tini \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin wisecow

# Debian installs fortune and cowsay under /usr/games
ENV PATH="/usr/games:${PATH}"

COPY --chmod=0755 wisecow.sh /app/wisecow.sh

# wisecow.sh creates a FIFO in its working directory. /tmp is writable by any user, and in
# Kubernetes it is the only writable path (an emptyDir under a read-only root filesystem).
WORKDIR /tmp
USER 10001
EXPOSE 4499

ENTRYPOINT ["/usr/bin/tini", "-g", "--"]
CMD ["/app/wisecow.sh"]
