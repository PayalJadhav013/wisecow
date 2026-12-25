#!/usr/bin/env bash
# Cow wisdom web server. socat starts one handler per connection,
# so concurrent requests (users and health probes) do not collide.

SRVPORT="${SRVPORT:-4499}"
SRVBIND="${SRVBIND:-0.0.0.0}"

handleRequest() {
    local line body
    # Read the request line and headers up to the blank line
    while IFS= read -r -t 5 line; do
        [ -z "${line%$'\r'}" ] && break
    done

    body="$(cowsay "$(fortune)")"
    local LC_ALL=C   # make ${#body} count bytes
    printf 'HTTP/1.1 200 OK\r\n'
    printf 'Content-Type: text/plain; charset=utf-8\r\n'
    printf 'Content-Length: %d\r\n' "$(( ${#body} + 1 ))"
    printf 'Connection: close\r\n\r\n'
    printf '%s\n' "$body"
}

prerequisites() {
    local cmd
    for cmd in cowsay fortune socat; do
        command -v "$cmd" >/dev/null 2>&1 || { echo "Install prerequisites: $cmd"; exit 1; }
    done
}

main() {
    prerequisites
    echo "Wisdom served on port=$SRVPORT..."
    exec socat "TCP-LISTEN:${SRVPORT},bind=${SRVBIND},fork,reuseaddr" \
        "EXEC:bash $(readlink -f "$0") handle"
}

if [ "${1:-}" = "handle" ]; then handleRequest; else main; fi
