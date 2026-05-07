FROM alpine:3.19

RUN apk add --no-cache \
    bash \
    curl \
    openssl \
    netcat-openbsd \
    util-linux

WORKDIR /deploykit

COPY . .

RUN chmod +x bin/dk tests/run_tests.sh

ENV DEPLOYKIT_ROOT=/deploykit

CMD ["bash", "tests/run_tests.sh"]
