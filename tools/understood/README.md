# The phone's small model (ADR-0180)

FunctionGemma 270M, fine-tuned to turn a sentence Ask's rules missed into one
call from a short list - `task_done`, `task_drop`, `task_move`,
`class_attended`, `class_missed`, `gym_done`, `gym_skipped`, `practised`,
`spent`, `water`, `meal`, `remind`, `ask_day`, or `none`. The core reads the
call (`crates/core/src/understood.rs`) and decides everything after it.

Everything here runs on a CPU. About 25 minutes to train on a 4-core machine
with AMX; the conversion takes a few minutes more.

## The files

| File | What |
|---|---|
| `data.py` | Writes the training sentences from templates and slot lists. Seeded, so the same file every time. **No reader's words**: training on them would need its own consent op and ADR (AGENTS.md rule 4). Skips any sentence that is in a test set |
| `test.jsonl` | 144 sentences written by hand on 15 Nov 2026. Round one was scored on it, and round two's data was shaped by what round one got wrong, so it is a **development set** now, not a held-out one |
| `test2.jsonl` | 70 more, written after round one. Some of their phrasings were added to round two's templates by mistake and then removed before training; treat it as nearly held out |
| `test3.jsonl` | 68, written after round two's data was frozen and never used to change it: **the held-out number** |
| `fmt.py` | The one prompt and call format. Must match `brain_core::understood::prompt`; a core test reads this file to check |
| `train.py` | The fine-tune: embeddings frozen, loss on the call only, bf16 autocast |
| `eval.py` | Scores a checkpoint in PyTorch: the right call, and arguments the core would look up the same way; `--dump` writes what it wrote for the core's scorer |
| `convert.py` | Writes the int8 `.litertlm` the phone runs, and prints its SHA-256 |
| `device_eval.py` | Scores the `.litertlm` with LiteRT-LM itself, through the raw-prompt session the phone opens |

`crates/core/examples/understood_check.rs` checks that every line in a data or
test file teaches a call the core reads - names the sentence says, a time the
core turns into a day:

```bash
cargo run -p brain-core --example understood_check < train.jsonl
```

`crates/core/examples/understood_score.rs` scores what a model wrote
**through the core**, as the app reads it - the number that matters:

```bash
python tools/understood/device_eval.py --model out/understood.litertlm \
    --data tools/understood/test3.jsonl --dump dump.jsonl
cargo run -p brain-core --example understood_score < dump.jsonl
```

## Making the model again

Two Python environments, because the converter pins an older torch:

```bash
python -m venv ml && . ml/bin/activate
pip install --index-url https://download.pytorch.org/whl/cpu torch
pip install transformers datasets accelerate sentencepiece safetensors huggingface_hub
python -c "from huggingface_hub import snapshot_download as s; s('unsloth/functiongemma-270m-it', local_dir='fg-base')"
python tools/understood/data.py > train.jsonl
python tools/understood/train.py --base fg-base --data train.jsonl --out fg-saekhi --epochs 2
python tools/understood/eval.py --model fg-saekhi --data tools/understood/test3.jsonl
```

```bash
uv venv -p 3.12 conv && . conv/bin/activate
uv pip install --index-url https://download.pytorch.org/whl/cpu "torch==2.14.*"
uv pip install litert-torch litert-lm "transformers==4.57.1" tensorflow-cpu
python tools/understood/convert.py --checkpoint fg-saekhi --out out/
python tools/understood/device_eval.py --model out/understood.litertlm --data tools/understood/test3.jsonl
```

`unsloth/functiongemma-270m-it` is Google's checkpoint mirrored without the
licence click; its `model.safetensors` is the same size as Google's
(536,223,056 bytes) and hashes to `af4f8a7c...427b`. Either way the weights
are under the [Gemma Terms of Use](https://ai.google.dev/gemma/terms), which a
redistributed file must carry.

## Shipping a new model

Every retraining changes the file's hash. The phone refuses a download whose
SHA-256 is not the one it was built with, so a new model needs:

1. the file hosted at a stable address (`BRAIN_MODEL_URL`);
2. its hash in the build (`BRAIN_MODEL_SHA256`, `tools/build-apk.cjs`);
3. its scores in the ADR or a new one, held-out set first.
