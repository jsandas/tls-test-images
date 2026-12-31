FROM alpine

RUN apk add --no-cache openssl postfix cyrus-sasl ca-certificates bash \
    && rm -rf /var/cache/apk/* \
    && newaliases

RUN mkdir -p /etc/postfix/certs

RUN openssl req -x509 -newkey rsa:4096 \
    -days 365 -nodes \
    -subj "/C=US/ST=Denial/L=Springfield/O=Dis/CN=www.example.com" \
    -keyout /etc/postfix/certs/cert-rsa.key \
    -out /etc/postfix/certs/cert-rsa.pem

COPY docker-entrypoint.sh /
RUN chmod +x /docker-entrypoint.sh

EXPOSE 25 465 587

STOPSIGNAL SIGTERM

ENTRYPOINT ["/docker-entrypoint.sh"]

CMD ["postfix", "start-fg"]
