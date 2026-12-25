# Wisecow - cow wisdom web server (bash + fortune + cowsay + netcat)
FROM debian:bookworm-slim

# fortune-mod + fortunes-min : random quotes
# cowsay                     : ASCII cow
# netcat-openbsd             : provides `nc -lN` used by wisecow.sh
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        fortune-mod fortunes-min cowsay netcat-openbsd \
    && rm -rf /var/lib/apt/lists/*

# fortune and cowsay are installed in /usr/games on Debian
ENV PATH="/usr/games:${PATH}"

# Run as an unprivileged user; the script creates a FIFO in its working dir
RUN useradd --create-home --uid 10001 wisecow
WORKDIR /app
COPY --chown=wisecow:wisecow wisecow.sh .
# strip any CRLF line endings (e.g. checked out on Windows) so the shebang works
RUN sed -i 's/\r$//' wisecow.sh && chmod +x wisecow.sh && chown wisecow:wisecow /app

USER 10001
EXPOSE 4499

CMD ["./wisecow.sh"]
