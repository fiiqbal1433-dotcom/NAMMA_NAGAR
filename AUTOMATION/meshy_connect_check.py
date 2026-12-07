"""Non-destructive Meshy connectivity & account preflight check.

Does NOT consume credits or purchase subscriptions.
If MESHY_API_KEY is set in the environment, queries read-only /openapi/v1/balance (0 credit cost).
"""

import json
import os
import urllib.error
import urllib.request


def probe_url(url: str) -> dict:
    req = urllib.request.Request(url, method="HEAD", headers={"User-Agent": "NammaNagar-StudioCheck/1.0"})
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            return {"url": url, "reachable": True, "status": resp.status}
    except urllib.error.HTTPError as exc:
        # 401/403/405 still proves the endpoint is live & reachable over TLS
        return {"url": url, "reachable": True, "status": exc.code}
    except Exception as exc:
        return {"url": url, "reachable": False, "error": f"{type(exc).__name__}: {exc}"}


def check_balance(api_key: str) -> dict:
    req = urllib.request.Request(
        "https://api.meshy.ai/openapi/v1/balance",
        method="GET",
        headers={
            "Authorization": f"Bearer {api_key}",
            "User-Agent": "NammaNagar-StudioCheck/1.0",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            return {"authenticated": True, "status": resp.status, "data": json.loads(resp.read().decode("utf-8"))}
    except urllib.error.HTTPError as exc:
        return {"authenticated": False, "status": exc.code, "error": exc.reason}
    except Exception as exc:
        return {"authenticated": False, "error": f"{type(exc).__name__}: {exc}"}


def main():
    api_key = os.environ.get("MESHY_API_KEY", "").strip()
    report = {
        "api_key_configured": bool(api_key),
        "endpoints": [
            probe_url("https://api.meshy.ai"),
            probe_url("https://mcp.meshy.ai/mcp"),
        ],
        "account_status": (
            check_balance(api_key)
            if api_key
            else {
                "authenticated": False,
                "reason": "MESHY_API_KEY not configured (Free plan does not include API keys; Pro plan or OAuth sign-in required for MCP/API).",
            }
        ),
    }
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
