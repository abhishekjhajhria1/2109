"""Scores the converted .litertlm on the test set with LiteRT-LM itself -
the runtime the phone uses - through the same raw-prompt session the phone
opens (ADR-0180), so the number is the phone's and not PyTorch's.

    python tools/understood/device_eval.py --model out/understood.litertlm \
        --data tools/understood/test.jsonl

The prompt is fmt.py's less the <bos> the runtime adds - which is exactly
`brain_core::understood::prompt`, as a core test checks.
"""

import argparse
import json
import time
from collections import Counter

import litert_lm

from eval import same
from fmt import parse, prompt


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", required=True)
    ap.add_argument("--data", required=True)
    ap.add_argument("--show", action="store_true")
    ap.add_argument("--dump", help="write each line with what the model wrote, for the core's scorer")
    args = ap.parse_args()
    dump = open(args.dump, "w", encoding="utf-8") if args.dump else None
    rows = [json.loads(l) for l in open(args.data, encoding="utf-8") if l.strip()]
    engine = litert_lm.Engine(args.model, backend=litert_lm.Backend.CPU(), max_num_tokens=512)
    # Greedy, as the phone asks: the same sentence, the same call.
    greedy = litert_lm.SamplerConfig(top_k=1, top_p=1.0, temperature=1.0, seed=0)
    score, misses = Counter(), []
    started = time.time()
    first = None
    for row in rows:
        text = prompt(row["said"]).removeprefix("<bos>")
        # The phone's `Engine.createSession(SessionConfig(...))` with the
        # model's template left empty: the prompt goes in as written.
        with engine.create_session(sampler_config=greedy) as session:
            session.run_prefill([text])
            out = session.run_decode().texts[0]
        if first is None:
            first = repr(out)
        if dump:
            dump.write(json.dumps({**row, "output": out}, ensure_ascii=False) + "\n")
        call, got = parse(out)
        ok = call == row["call"] and same(row["args"], got, True)
        score["usable"] += ok
        score["call"] += call == row["call"]
        score["false"] += row["call"] == "none" and call != "none"
        if not ok:
            misses.append((row["said"], row["call"], row["args"], out))
    n = len(rows)
    print(f"first output, raw: {first}")
    print(f"{n} lines in {time.time()-started:.0f}s")
    print(f"call   {score['call']}/{n} = {100*score['call']/n:.1f}%")
    print(f"usable {score['usable']}/{n} = {100*score['usable']/n:.1f}%")
    print(f"false offers on none lines: {score['false']}")
    if args.show:
        for m in misses:
            print("-", m)


if __name__ == "__main__":
    main()
