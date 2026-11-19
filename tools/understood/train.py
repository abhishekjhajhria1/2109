"""Fine-tunes FunctionGemma 270M on Saekhi's actions (ADR-0180), on a CPU.

    python tools/understood/train.py --base fg-base --data train.jsonl --out fg-saekhi

The embeddings (tied to the output layer, 168M of the 270M parameters) are
frozen: the model keeps its whole vocabulary and learns which call a sentence
is. The loss is taken only on the call, and the output layer is run only where
the call is, which is most of the saving on a CPU. bf16 autocast uses the
CPU's matrix units where it has them.
"""

import argparse
import json
import math
import os
import random
import time

import torch
import torch.nn.functional as F
from transformers import AutoModelForCausalLM, AutoTokenizer

from fmt import completion, prompt


def load(path):
    return [json.loads(line) for line in open(path, encoding="utf-8") if line.strip()]


def encode(tok, row):
    p = tok(prompt(row["said"]), add_special_tokens=False).input_ids
    c = tok(completion(row["call"], row["args"]), add_special_tokens=False).input_ids
    return p + c, [-100] * len(p) + c


def batches(rows, size, rng):
    order = list(range(len(rows)))
    rng.shuffle(order)
    for i in range(0, len(order), size):
        yield [rows[j] for j in order[i:i + size]]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", required=True)
    ap.add_argument("--data", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--epochs", type=float, default=3)
    ap.add_argument("--batch", type=int, default=16)
    ap.add_argument("--lr", type=float, default=5e-5)
    ap.add_argument("--threads", type=int, default=4)
    ap.add_argument("--max-steps", type=int, default=0)
    args = ap.parse_args()
    torch.manual_seed(0)
    torch.set_num_threads(args.threads)
    rng = random.Random(0)

    tok = AutoTokenizer.from_pretrained(args.base)
    model = AutoModelForCausalLM.from_pretrained(args.base, torch_dtype=torch.float32, attn_implementation="eager")
    model.train()
    for p in model.model.embed_tokens.parameters():
        p.requires_grad = False
    trainable = [p for p in model.parameters() if p.requires_grad]
    print(f"trainable {sum(p.numel() for p in trainable)/1e6:.1f}M of {sum(p.numel() for p in model.parameters())/1e6:.1f}M", flush=True)

    rows = [encode(tok, r) for r in load(args.data)]
    steps_per_epoch = math.ceil(len(rows) / args.batch)
    total = args.max_steps or int(steps_per_epoch * args.epochs)
    warmup = max(10, total // 20)
    opt = torch.optim.AdamW(trainable, lr=args.lr, weight_decay=0.0)
    sched = torch.optim.lr_scheduler.LambdaLR(
        opt, lambda s: min(1.0, (s + 1) / warmup) * 0.5 * (1 + math.cos(math.pi * min(1.0, s / total)))
    )
    pad = tok.pad_token_id
    step, started = 0, time.time()
    while step < total:
        for batch in batches(rows, args.batch, rng):
            if step >= total:
                break
            width = max(len(ids) for ids, _ in batch)
            ids = torch.full((len(batch), width), pad)
            labels = torch.full((len(batch), width), -100)
            mask = torch.zeros((len(batch), width), dtype=torch.long)
            for i, (x, y) in enumerate(batch):
                ids[i, : len(x)] = torch.tensor(x)
                labels[i, : len(y)] = torch.tensor(y)
                mask[i, : len(x)] = 1
            with torch.autocast("cpu", dtype=torch.bfloat16):
                hidden = model.model(input_ids=ids, attention_mask=mask).last_hidden_state
                # Predict token t+1 from position t, only where t+1 is the call.
                target = labels[:, 1:]
                where = target != -100
                h = hidden[:, :-1][where]
                logits = model.lm_head(h).float()
                cap = model.config.final_logit_softcapping
                if cap:
                    logits = torch.tanh(logits / cap) * cap
            loss = F.cross_entropy(logits, target[where])
            loss.backward()
            torch.nn.utils.clip_grad_norm_(trainable, 1.0)
            opt.step()
            sched.step()
            opt.zero_grad(set_to_none=True)
            step += 1
            if step % 10 == 0 or step == 1:
                rate = (time.time() - started) / step
                print(f"step {step}/{total} loss {loss.item():.4f} {rate:.1f}s/step eta {rate*(total-step)/60:.0f} min", flush=True)
    model.save_pretrained(args.out)
    tok.save_pretrained(args.out)
    # The SentencePiece file the .litertlm carries; a fast tokenizer's save
    # leaves it out.
    import shutil
    shutil.copy(os.path.join(args.base, "tokenizer.model"), args.out)
    print("saved", args.out, flush=True)


if __name__ == "__main__":
    main()
