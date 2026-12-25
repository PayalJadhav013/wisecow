FROM debian:trixie-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends fortune-mod fortunes-min cowsay socat \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin wisecow

ENV PATH="/usr/games:${PATH}"
WORKDIR /app
COPY --chmod=0755 wisecow.sh .

USER 10001
EXPOSE 4499
CMD ["/app/wisecow.sh"]
