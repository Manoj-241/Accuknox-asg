
#!/usr/bin/env python3

import argparse
import logging
import time
from urllib.request import Request, urlopen
from urllib.error import HTTPError, URLError

logging.basicConfig(
    filename="health.log",
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s"
)

def check_application(url, timeout, keyword=None):
    try:
        request = Request(
            url,
            headers={"User-Agent": "ApplicationHealthChecker/1.0"}
        )

        with urlopen(request, timeout=timeout) as response:
            status = response.status
            body = response.read().decode("utf-8", errors="ignore")

            if 200 <= status < 300:
                if keyword and keyword.lower() not in body.lower():
                    return False, status, "Expected content not found"

                return True, status, "Application is healthy"

            return False, status, "Unexpected HTTP status"

    except HTTPError as error:
        return False, error.code, "HTTP error"

    except (URLError, TimeoutError, OSError) as error:
        return False, None, str(error)


def monitor_application(url, retries, timeout, interval, keyword):
    print(f"\nMonitoring application: {url}")

    for attempt in range(1, retries + 1):
        healthy, status, message = check_application(
            url, timeout, keyword
        )

        if healthy:
            result = f"UP | HTTP {status} | {message}"
            print(f"Attempt {attempt}: {result}")
            logging.info("%s | %s", url, result)
            return True

        result = f"DOWN | HTTP {status} | {message}"
        print(f"Attempt {attempt}: {result}")
        logging.warning("%s | %s", url, result)

        if attempt < retries:
            time.sleep(interval)

    print("FINAL STATUS: DOWN")
    logging.error("%s | Application unavailable after %s attempts", url, retries)
    return False


def main():
    parser = argparse.ArgumentParser(
        description="Application Health Monitoring Tool"
    )

    parser.add_argument("url", help="Application URL to monitor")
    parser.add_argument("--retries", type=int, default=3)
    parser.add_argument("--timeout", type=int, default=5)
    parser.add_argument("--interval", type=int, default=2)
    parser.add_argument("--keyword", help="Expected text in the response")

    args = parser.parse_args()

    if args.retries < 1 or args.timeout < 1 or args.interval < 0:
        parser.error("Retries and timeout must be positive; interval cannot be negative")

    is_healthy = monitor_application(
        args.url,
        args.retries,
        args.timeout,
        args.interval,
        args.keyword
    )

    raise SystemExit(0 if is_healthy else 1)


if __name__ == "__main__":
    main()
