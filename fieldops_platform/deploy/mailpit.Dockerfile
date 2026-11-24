FROM axllent/mailpit:v1.34.0@sha256:23a2ef85bc50853ab3093645d1d64679afd8887e89da5e48a88940c172591a4e AS mailpit
FROM alpine:3.22@sha256:49340b346798875b5592e5d420241f2f9cfba5f47e62ebb1446a1b34734e898f

COPY --from=mailpit /mailpit /mailpit
COPY deploy/mailpit-entrypoint.sh /usr/local/bin/mailpit-entrypoint

RUN chmod 0555 /usr/local/bin/mailpit-entrypoint

ENTRYPOINT ["/usr/local/bin/mailpit-entrypoint"]
