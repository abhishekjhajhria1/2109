"""The one prompt the small model is trained and asked under (ADR-0180).

The phone builds the same text: `BRIEF` must match
`brain_core::understood::BRIEF` and the Android side, or the model is asked a
question it was not taught.
"""

BRIEF = "Saekhi: read what the reader says as one action."


def prompt(said: str) -> str:
    """The developer turn, the reader's words, and the model's turn opened."""
    return (
        f"<bos><start_of_turn>developer\n{BRIEF}<end_of_turn>\n"
        f"<start_of_turn>user\n{said.strip()}<end_of_turn>\n"
        f"<start_of_turn>model\n"
    )


def completion(call: str, args: dict) -> str:
    """The call, in FunctionGemma's own form, keys in order, every value
    escaped, ended by the token generation stops on."""
    body = ",".join(f"{k}:<escape>{v}<escape>" for k, v in sorted(args.items()))
    return f"<start_function_call>call:{call}{{{body}}}<end_function_call><start_function_response>"


def parse(output: str):
    """(call, args) from what the model wrote, or (None, {}). Mirrors the
    core's reader closely enough to score; the core's is the one that counts."""
    start = output.find("call:")
    if start < 0:
        return None, {}
    rest = output[start + 5:]
    brace = rest.find("{")
    if brace < 0:
        return None, {}
    name = rest[:brace].strip()
    body = rest[brace + 1:]
    end = body.rfind("}")
    body = body[:end] if end >= 0 else body
    args = {}
    for part in body.split("<escape>,"):
        if ":" not in part:
            continue
        k, v = part.split(":", 1)
        args[k.strip()] = v.replace("<escape>", "").strip()
    return name, args
