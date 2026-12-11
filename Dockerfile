FROM ubuntu:24.04

ENV PATH="/usr/games:${PATH}"

RUN apt-get update && apt-get install -y fortune-mod cowsay netcat-openbsd

RUN groupadd --gid 1001 wisecow && useradd --uid 1001 --gid 1001 --create-home --home-dir /app wisecow

WORKDIR /app
COPY --chown=1001:1001 wisecow.sh .
RUN chmod +x wisecow.sh

USER 1001
ENTRYPOINT ["./wisecow.sh"]
