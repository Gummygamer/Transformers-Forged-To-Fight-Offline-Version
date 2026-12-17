"""Build the offline route bank with Laya 0.6.0 and its typed-decisions checkpoint."""
import argparse
import json
import random
from pathlib import Path

OUTPUT = Path(__file__).resolve().parents[1] / "Server/data/daily_routes.json"
DIRECTIONS = {"left": -1, "center": 0, "right": 1}
QUESTION = {"route": {
    "type": "choice",
    "instructions": "Which route best fits this convoy's objective?",
    "criteria": {"left": "flank through cover", "center": "direct assault",
                 "right": "detour for supplies"},
}}


def generate(agent):
    rng = random.Random(310)
    scores = {}
    for objective in ("avoid detection", "reach the boss quickly", "repair the squad"):
        for terrain in ("ruins", "open ground", "narrow pass"):
            state = f"Crossing {terrain}. Priority: {objective}."
            answer = agent.predict(state, QUESTION)["answers"]["route"]
            scores[state] = answer["probabilities"]
    routes = []
    for _ in range(500):
        columns = [5]
        for _ in range(10):
            weights = rng.choice(list(scores.values()))
            options = [k for k, delta in DIRECTIONS.items() if 1 <= columns[-1] + delta <= 9]
            choice = rng.choices(options, weights=[weights[k] for k in options])[0]
            columns.append(columns[-1] + DIRECTIONS[choice])
        if len(set(columns[:7])) >= 3 and all(r[:7] != columns[:7] for r in routes):
            routes.append(columns)
        if len(routes) == 64:
            return routes
    raise RuntimeError("Insufficient distinct routes, leaving existing bank unchanged")


if __name__ == "__main__":
    import laya

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checkpoint", help="Local typed-decisions checkpoint directory")
    args = parser.parse_args()
    routes = generate(laya.load(args.checkpoint, device="cpu"))
    OUTPUT.write_text("[\n  " + ",\n  ".join(map(json.dumps, routes)) + "\n]\n")
