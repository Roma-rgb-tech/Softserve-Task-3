import json
import time

import requests

TIMEOUT_SECONDS = 10
NAMESPACE = "PageChecker"


def check(url):
    try:
        response = requests.get(url, timeout=TIMEOUT_SECONDS)
        return response.status_code, None
    except requests.RequestException as error:
        return None, type(error).__name__


def lambda_handler(event, context):
    url = event["url"]
    status_code, error = check(url)
    available = int(status_code == 200)

    print(json.dumps({
        "_aws": {
            "Timestamp": int(time.time() * 1000),
            "CloudWatchMetrics": [{
                "Namespace": NAMESPACE,
                "Dimensions": [["Url"]],
                "Metrics": [{"Name": "SiteAvailable", "Unit": "Count"}],
            }],
        },
        "Url": url,
        "SiteAvailable": available,
        "StatusCode": status_code,
        "Error": error,
    }))

    return {"url": url, "available": bool(available), "status_code": status_code, "error": error}
