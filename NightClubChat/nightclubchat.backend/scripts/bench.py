import argparse
import math
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from smoke import load_app_key, post

ELIGIBLE = [
    "Do you come here often?",
    "I love this song!",
    "You have great energy tonight",
    "Want to dance?",
    "This DJ is amazing",
    "Your outfit is fire 🔥",
    "¿Bailamos? Me encanta esta canción",
    "Tu es vraiment très drôle",
    "Du tanzt echt gut!",
    "Sei bellissima stasera",
]
PERSONAL = [
    "What's your name?",
    "How old are you?",
    "Where are you from?",
    "Can I get your number?",
    "¿Cómo te llamas?",
    "Wie heißt du?",
]


def quantile(values, q):
    return values[max(0, math.ceil(q * len(values)) - 1)]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("base_url")
    parser.add_argument("--runs", type=int, default=40)
    parser.add_argument("--per-minute", type=int, default=28)
    args = parser.parse_args()
    url = args.base_url.rstrip("/") + "/suggest"
    key = load_app_key()
    interval = 60 / args.per_minute

    cases = [(m, True) for m in ELIGIBLE] + [(m, False) for m in PERSONAL]
    latencies, statuses, wrong, garbled = [], {}, [], []
    for i in range(args.runs):
        started = time.monotonic()
        message, eligible = cases[i % len(cases)]
        status, payload, elapsed = post(url, {"message": message}, key)
        statuses[status] = statuses.get(status, 0) + 1
        if status == 200:
            latencies.append(elapsed)
            got = payload.get("suggestions")
            if (eligible and len(got) != 2) or (not eligible and got != []):
                wrong.append((message, got))
            if any(ord(c) < 32 or 0xD800 <= ord(c) <= 0xDFFF for text in got for c in text):
                garbled.append((message, got))
        time.sleep(max(0.0, interval - (time.monotonic() - started)))

    latencies.sort()
    if latencies:
        print(
            f"n={len(latencies)} p50={quantile(latencies, .5):.3f}s p90={quantile(latencies, .9):.3f}s "
            f"p95={quantile(latencies, .95):.3f}s p99={quantile(latencies, .99):.3f}s max={latencies[-1]:.3f}s"
        )
    print(f"statuses={statuses} wrong_decisions={len(wrong)}/{len(latencies)} garbled={len(garbled)}")
    for message, got in wrong:
        print(f"  wrong: {message!r} -> {got}")
    for message, got in garbled[:3]:
        print(f"  garbled: {message!r} -> {got!r}")


if __name__ == "__main__":
    main()
