"""Converts the fine-tuned model into the .litertlm file the phone runs
(ADR-0180), int8, with the tokenizer and the tokens generation stops on.

    python tools/understood/convert.py --checkpoint fg-saekhi --out out/

Run in a Python with `litert-torch`, `litert-lm` and `tensorflow-cpu`
(README). Two steps: the model to an int8 .tflite (minutes; kept, so a second
run skips it), then the .tflite, the tokenizer and the metadata into one
.litertlm with `litert_lm_builder`'s own API - the bundler inside
litert-torch 0.10 calls a builder API that litert-lm-builder 0.19 no longer
has. Prints the file's size and SHA-256: the hash goes into the build
(`BRAIN_MODEL_SHA256`), and the phone refuses any download that differs.
"""

import argparse
import glob
import hashlib
import os

# A sentence and its call fit in 128 prompt tokens; 512 is room to spare.
PREFILL = 128
CONTEXT = 512

# <bos>; the core's prompt leaves it out for the runtime to add.
START = 2
# The call is complete at <end_function_call>; the others are the model's
# own ways of stopping.
STOPS = ["<end_function_call>", "<start_function_response>", "<end_of_turn>"]


def tflite(checkpoint, work, name):
    found = sorted(glob.glob(os.path.join(work, f"{name}*.tflite")))
    if found:
        return found[0]
    from litert_torch.generative.examples.gemma3 import gemma3
    from litert_torch.generative.layers import kv_cache as kv_utils
    from litert_torch.generative.utilities import converter
    from litert_torch.generative.utilities.export_config import ExportConfig

    model = gemma3.build_model_270m(checkpoint)
    export = ExportConfig()
    export.kvcache_layout = kv_utils.KV_LAYOUT_TRANSPOSED
    export.mask_as_input = True
    converter.convert_to_tflite(
        model,
        output_path=work,
        output_name_prefix=name,
        prefill_seq_len=[PREFILL],
        kv_cache_max_len=CONTEXT,
        quantize="dynamic_int8",
        export_config=export,
    )
    return sorted(glob.glob(os.path.join(work, f"{name}*.tflite")))[0]


def bundle(tflite_path, tokenizer, out_path, work):
    import litert_lm_builder as b
    from litert_lm_builder.runtime.proto import llm_metadata_pb2, llm_model_type_pb2

    meta = llm_metadata_pb2.LlmMetadata()
    meta.start_token.token_ids.ids.append(START)
    for token in STOPS:
        meta.stop_tokens.add().token_str = token
    meta.max_num_tokens = CONTEXT
    # Generic, with no prompt template: the phone sends the core's prompt as
    # written (`brain_understood_prompt`), and nothing wraps it.
    meta.llm_model_type.CopyFrom(
        llm_model_type_pb2.LlmModelType(generic_model=llm_model_type_pb2.GenericModel())
    )
    meta_path = os.path.join(work, "llm_metadata.pb")
    with open(meta_path, "wb") as f:
        f.write(meta.SerializeToString())

    builder = b.LitertLmFileBuilder()
    builder.add_system_metadata(b.Metadata(key="Authors", value="Saekhi", dtype=b.DType.STRING))
    builder.add_llm_metadata(meta_path)
    builder.add_sentencepiece_tokenizer(tokenizer)
    builder.add_tflite_model(tflite_path, "TF_LITE_PREFILL_DECODE")
    with open(out_path, "wb") as f:
        builder.build(f)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--checkpoint", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--name", default="understood")
    args = ap.parse_args()
    work = os.path.join(args.out, "work")
    os.makedirs(work, exist_ok=True)

    model = tflite(args.checkpoint, work, args.name)
    out_path = os.path.join(args.out, f"{args.name}.litertlm")
    bundle(model, os.path.join(args.checkpoint, "tokenizer.model"), out_path, work)
    digest = hashlib.sha256(open(out_path, "rb").read()).hexdigest()
    print(f"{out_path}: {os.path.getsize(out_path)} bytes, sha256 {digest}")


if __name__ == "__main__":
    main()
