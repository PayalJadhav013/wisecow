#!/usr/bin/env python3
"""Report whether web applications are UP or DOWN from their HTTP status.

UP means a 2xx response (redirects are followed). Anything else, including
timeouts, refused connections and TLS errors, is DOWN.
Exit code: 0 if all URLs are up, 1 otherwise.
"""
import argparse
import http.client
import logging
import ssl
import sys
import time
import urllib.error
import urllib.request


def check(url, timeout, context):
    """Return (is_up, detail) for one request."""
    start = time.monotonic()
    try:
        with urllib.request.urlopen(url, timeout=timeout, context=context) as response:
            status = response.status
    except urllib.error.HTTPError as error:  # 4xx and 5xx
        return False, f"HTTP {error.code}"
    except urllib.error.URLError as error:  # DNS, refused, TLS
        return False, str(error.reason)
    except (OSError, http.client.HTTPException, ValueError) as error:
        return False, f"{type(error).__name__}: {error}"
    elapsed_ms = (time.monotonic() - start) * 1000
    return 200 <= status < 300, f"HTTP {status} in {elapsed_ms:.0f} ms"


def check_with_retries(url, args, context):
    for attempt in range(1, args.retries + 1):
        up, detail = check(url, args.timeout, context)
        if up:
            break
        if attempt < args.retries:
            time.sleep(1)
    logging.log(logging.INFO if up else logging.ERROR,
                "%s %s (%s)", "UP  " if up else "DOWN", url, detail)
    return up


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("urls", nargs="+")
    parser.add_argument("--timeout", type=float, default=5, help="seconds")
    parser.add_argument("--retries", type=int, default=3, help="attempts before DOWN")
    parser.add_argument("--interval", type=float, default=0,
                        help="repeat every N seconds (0 = run once)")
    parser.add_argument("--cacert", help="CA or self-signed certificate to trust")
    parser.add_argument("--log-file", help="also write results to this file")
    args = parser.parse_args()
    if args.retries < 1:
        parser.error("--retries must be at least 1")

    handlers = [logging.StreamHandler(sys.stdout)]
    if args.log_file:
        handlers.append(logging.FileHandler(args.log_file))
    logging.basicConfig(level=logging.INFO, handlers=handlers,
                        format="%(asctime)s %(message)s")

    context = ssl.create_default_context(cafile=args.cacert)
    try:
        while True:
            results = [check_with_retries(url, args, context) for url in args.urls]
            if not args.interval:
                return 0 if all(results) else 1
            time.sleep(args.interval)
    except KeyboardInterrupt:
        return 130


if __name__ == "__main__":
    sys.exit(main())
