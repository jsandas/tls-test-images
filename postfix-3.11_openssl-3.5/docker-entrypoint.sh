#!/bin/bash
set -e

trap 'exit 0' TERM INT QUIT

# Set hostname and relay
postconf -e "myhostname=${POSTFIX_HOSTNAME:-localhost}"
postconf -e "relayhost=${POSTFIX_RELAY_HOST:-}"

# SASL relay auth (if credentials provided)
if [ -n "${POSTFIX_RELAY_USER:-}" ]; then
  echo "${POSTFIX_RELAY_HOST:-} ${POSTFIX_RELAY_USER}:${POSTFIX_RELAY_PASSWORD:-}" \
    > /etc/postfix/sasl_passwd
  postmap lmdb:/etc/postfix/sasl_passwd
  postconf -e "smtp_sasl_auth_enable=yes"
  postconf -e "smtp_sasl_password_maps=lmdb:/etc/postfix/sasl_passwd"
fi

# Log to stdout
postconf -e "maillog_file=/dev/stdout"

# Ensure aliases database exists and disable postmaster error notices
if [ ! -f /etc/postfix/aliases.lmdb ]; then
  newaliases
fi
postconf -e "notify_classes="
postconf -e "smtpd_peername_lookup=no"

# Locate TLS certificate (.crt preferred, fallback .pem) and private key (.key)
CERT_FILE=$(find /etc/postfix/certs -maxdepth 1 -type f -iname '*.pem' | sort | head -n 1)
KEY_FILE=$(find /etc/postfix/certs -maxdepth 1 -type f -iname '*.key' | sort | head -n 1)

if [ -n "$CERT_FILE" ] && [ -n "$KEY_FILE" ]; then
  chmod 644 "$CERT_FILE" 2>/dev/null || true
  chmod 400 "$KEY_FILE" 2>/dev/null || true

  # /etc/postfix/main.cf — enable STARTTLS on port 25
  postconf -e "smtpd_tls_cert_file=$CERT_FILE"
  postconf -e "smtpd_tls_key_file=$KEY_FILE"
  postconf -e "smtpd_tls_security_level=may"

  # /etc/postfix/master.cf — port 587 (submission, STARTTLS)
  postconf -M "submission/inet=submission inet n - n - - smtpd"
  postconf -P "submission/inet/syslog_name=postfix/submission"
  postconf -P "submission/inet/smtpd_tls_security_level=encrypt"

  # /etc/postfix/master.cf — port 465 (submissions/smtps, implicit TLS)
  postconf -M "submissions/inet=submissions inet n - n - - smtpd"
  postconf -P "submissions/inet/syslog_name=postfix/submissions"
  postconf -P "submissions/inet/smtpd_tls_wrappermode=yes"
  postconf -P "submissions/inet/smtpd_tls_security_level=encrypt"
fi

if [ "${1:-}" = "postfix" ]; then
  POSTFIX_PID=""
  shutdown() {
    postfix stop 2>/dev/null || true
    if [ -n "$POSTFIX_PID" ]; then
      kill -TERM "$POSTFIX_PID" 2>/dev/null || true
      wait "$POSTFIX_PID" 2>/dev/null || true
    fi
    exit 0
  }
  trap shutdown TERM INT QUIT

  "$@" &
  POSTFIX_PID=$!
  wait "$POSTFIX_PID"
  exit $?
fi

trap - TERM INT QUIT
exec "$@"
