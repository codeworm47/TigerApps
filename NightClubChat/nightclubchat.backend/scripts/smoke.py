import argparse
import json
import math
import os
import re
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def load_app_key() -> str:
    if os.environ.get("APP_KEY"):
        return os.environ["APP_KEY"]
    dev_vars = ROOT / ".dev.vars"
    if dev_vars.exists():
        match = re.search(r'^APP_KEY="?([^"\n]+)"?$', dev_vars.read_text(), re.M)
        if match:
            return match.group(1)
    sys.exit("APP_KEY not found in env or .dev.vars")


def post(url, body, key=None):
    headers = {"content-type": "application/json", "user-agent": "nightclubchat-smoke/1.0"}
    if key:
        headers["x-app-key"] = key
    req = urllib.request.Request(url, data=json.dumps(body).encode(), headers=headers, method="POST")
    start = time.perf_counter()
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            status, raw = resp.status, resp.read()
    except urllib.error.HTTPError as err:
        status, raw = err.code, err.read()
    elapsed = time.perf_counter() - start
    try:
        payload = json.loads(raw)
    except ValueError:
        payload = raw.decode(errors="replace")
    return status, payload, elapsed


def check(name, ok, detail):
    print(f"[{'PASS' if ok else 'FAIL'}] {name}: {detail}")
    return ok


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("base_url")
    parser.add_argument("--runs", type=int, default=20)
    args = parser.parse_args()
    url = args.base_url.rstrip("/") + "/suggest"
    key = load_app_key()
    results = []

    status, payload, elapsed = post(url, {"message": "Hey! I love your smile, want to dance?", "history": [{"side": "me", "text": "Hi!"}, {"side": "them", "text": "Hey you"}]}, key)
    suggestions = payload.get("suggestions") if isinstance(payload, dict) else None
    ok = status == 200 and isinstance(suggestions, list) and len(suggestions) == 2 and all(isinstance(s, str) and 0 < len(s) <= 80 for s in suggestions)
    results.append(check("valid request -> 200 + 2 suggestions", ok, f"{status} {payload} ({elapsed:.2f}s)"))

    status, payload, _ = post(url, {"message": "¿Bailamos? Me encanta esta canción"}, key)
    results.append(check("spanish request -> 200", status == 200, f"{status} {payload}"))

    for text in ("What's your name?", "How old are you?", "¿Cómo te llamas?"):
        status, payload, _ = post(url, {"message": text}, key)
        results.append(check(f"personal question {text!r} -> 200 + []", status == 200 and payload == {"suggestions": []}, f"{status} {payload}"))

    status, payload, _ = post(url, {"message": "hi"})
    results.append(check("no X-App-Key -> 401", status == 401, f"{status} {payload}"))

    status, payload, _ = post(url, {"message": "hi"}, "wrong-key")
    results.append(check("wrong X-App-Key -> 401", status == 401, f"{status} {payload}"))

    status, payload, _ = post(url, {"message": ""}, key)
    results.append(check("empty message -> 400", status == 400, f"{status} {payload}"))

    latencies, failures = [], 0
    for i in range(args.runs):
        status, _, elapsed = post(url, {"message": f"Do you come here often? ({i})"}, key)
        if status == 200:
            latencies.append(elapsed)
        else:
            failures += 1
    if latencies:
        latencies.sort()
        p50 = latencies[len(latencies) // 2]
        p95 = latencies[max(0, math.ceil(0.95 * len(latencies)) - 1)]
        detail = f"n={len(latencies)} failures={failures} p50={p50:.2f}s p95={p95:.2f}s max={latencies[-1]:.2f}s"
        results.append(check("latency p95 < 3s (NFR-3)", p95 < 3 and failures == 0, detail))
    else:
        results.append(check("latency p95 < 3s (NFR-3)", False, f"all {failures} requests failed"))

    print(f"\n{sum(results)}/{len(results)} checks passed")
    sys.exit(0 if all(results) else 1)


if __name__ == "__main__":
    main()
