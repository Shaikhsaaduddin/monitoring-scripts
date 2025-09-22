#!/usr/bin/env python3
"""
app_health_check.py - Simple HTTP health check.
Usage:
  python3 app_health_check.py --url http://localhost:8000
  python3 app_health_check.py --url https://example.com --expected-content "Welcome"
"""

import argparse, time, logging, sys
import requests

def setup_logger(logfile):
    logger = logging.getLogger("app_health")
    logger.setLevel(logging.INFO)
    fh = logging.FileHandler(logfile)
    fh.setLevel(logging.INFO)
    fmt = logging.Formatter('%(asctime)s %(message)s', datefmt='%Y-%m-%d %H:%M:%S')
    fh.setFormatter(fmt)
    logger.addHandler(fh)
    sh = logging.StreamHandler()
    sh.setFormatter(fmt)
    logger.addHandler(sh)
    return logger

def check(url, timeout, expected_content=None):
    start = time.perf_counter()
    try:
        resp = requests.get(url, timeout=timeout)
        status = resp.status_code
        body = resp.text
        elapsed = (time.perf_counter() - start) * 1000.0
        up = (200 <= status < 300)
        if expected_content:
            up = up and (expected_content in body)
        return up, status, elapsed, None
    except Exception as e:
        elapsed = (time.perf_counter() - start) * 1000.0
        return False, None, elapsed, str(e)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--url", required=True, help="URL to check (include http:// or https://)")
    parser.add_argument("--timeout", type=float, default=5.0)
    parser.add_argument("--expected-content", default=None, help="Optional substring expected in response body")
    parser.add_argument("--logfile", default="app_health.log")
    args = parser.parse_args()
    logger = setup_logger(args.logfile)
    up, status, elapsed, err = check(args.url, args.timeout, args.expected_content)
    if up:
        logger.info(f"UP  – status={status} time={elapsed:.0f}ms url={args.url}")
        sys.exit(0)
    else:
        if err:
            logger.warning(f"DOWN – error='{err}' time={elapsed:.0f}ms url={args.url}")
        else:
            logger.warning(f"DOWN – status={status} time={elapsed:.0f}ms url={args.url}")
        sys.exit(2)

if __name__ == "__main__":
    main()
