"""Scores a model on the hand-written test set (ADR-0180).

    python tools/understood/eval.py --model fg-saekhi --data tools/understood/test.jsonl

Greedy decoding, as the phone runs it. Three numbers:

- call: the right function;
- exact: the right function and every argument, ignoring case and spaces;
- usable: the right function and arguments the core would look up the same
  way - a name's words, ignoring "the", "my", "a" - which is what decides
  whether the reader gets the right offer.

A wrong call on a `none` line is a false offer; a `none` on an action line is
a miss. Both are listed.
"""

import argparse
import json
import re
import time
from collections import Counter

import torch
from transformers import AutoModelForCausalLM, AutoTokenizer

from fmt import parse, prompt

STOP = {"the", "my", "a", "an", "that", "this"}


def words(value):
    return [w for w in re.findall(r"[a-z0-9]+", value.lower()) if w not in STOP]


def same(expected, got, lenient):
    if set(expected) != set(got):
        return False
    for k, v in expected.items():
        if lenient and k in ("task", "course", "skill", "on", "what", "subject"):
            if words(v) != words(got[k]):
                return False
        elif v.strip().lower() != got[k].strip().lower():
            return False
    return True


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", required=True)
    ap.add_argument("--data", required=True)
    ap.add_argument("--threads", type=int, default=4)
    ap.add_argument("--show", action="store_true")
    ap.add_argument("--dump", help="write each line with what the model wrote, for the core's scorer")
    args = ap.parse_args()
    dump = open(args.dump, "w", encoding="utf-8") if args.dump else None
    torch.set_num_threads(args.threads)
    tok = AutoTokenizer.from_pretrained(args.model)
    model = AutoModelForCausalLM.from_pretrained(args.model, torch_dtype=torch.float32, attn_implementation="eager")
    model.eval()
    rows = [json.loads(l) for l in open(args.data, encoding="utf-8") if l.strip()]
    score = Counter()
    by_call = Counter()
    by_call_ok = Counter()
    by_lang = Counter()
    by_lang_ok = Counter()
    misses = []
    started = time.time()
    for row in rows:
        ids = tok(prompt(row["said"]), add_special_tokens=False, return_tensors="pt").input_ids
        with torch.no_grad(), torch.autocast("cpu", dtype=torch.bfloat16):
            out = model.generate(ids, max_new_tokens=48, do_sample=False, eos_token_id=[1, 50, 106])
        text = tok.decode(out[0, ids.shape[1]:], skip_special_tokens=False)
        call, got = parse(text)
        if dump:
            dump.write(json.dumps({**row, "output": text}, ensure_ascii=False) + "\n")
        ok_call = call == row["call"]
        ok_exact = ok_call and same(row["args"], got, False)
        ok_usable = ok_call and same(row["args"], got, True)
        score["call"] += ok_call
        score["exact"] += ok_exact
        score["usable"] += ok_usable
        if row["call"] == "none" and call != "none":
            score["false offers"] += 1
        if row["call"] != "none" and call == "none":
            score["missed"] += 1
        by_call[row["call"]] += 1
        by_call_ok[row["call"]] += ok_usable
        by_lang[row["lang"]] += 1
        by_lang_ok[row["lang"]] += ok_usable
        if not ok_usable:
            misses.append((row["said"], row["call"], row["args"], text))
    n = len(rows)
    print(f"{n} lines in {time.time()-started:.0f}s")
    for k in ("call", "exact", "usable"):
        print(f"{k:7} {score[k]:3}/{n} = {100*score[k]/n:.1f}%")
    print(f"false offers on none lines: {score['false offers']}; actions read as none: {score['missed']}")
    print("usable by language:", {k: f"{by_lang_ok[k]}/{by_lang[k]}" for k in by_lang})
    print("usable by call:", {k: f"{by_call_ok[k]}/{by_call[k]}" for k in sorted(by_call)})
    if args.show:
        for said, call, expect, text in misses:
            print(f"- {said!r}: wanted {call} {expect}, got {text!r}")


if __name__ == "__main__":
    main()
