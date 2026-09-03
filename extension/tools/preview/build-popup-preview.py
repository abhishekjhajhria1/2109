"""Builds a clickable preview of the shipped popup.

The point is that nothing here is a mockup. `popup.html`, `popup.css` and
`popup.js` are read off disk and put on the page as they are; the only thing
that changes is `chrome.runtime.sendMessage`, which is answered from a fixture
instead of a service worker. If the preview looks wrong, the extension looks
wrong - which is the whole reason for building it this way rather than
hand-drawing a copy that can drift.

Two rewrites are unavoidable:

  - `:root` and the dark media query become `[data-sky]` attributes, so both
    themes can be shown on one page instead of following the reader's OS.
  - every other selector is scoped under `.frame`, so popup styles cannot
    escape into the page around them.
"""

import io
import os
import re
import sys

# Everything is relative to this file. An earlier version pointed at a
# session-scoped temp directory, so the builder only ran on the one machine
# that still had it - and the preview it produces is what proves the shipped
# extension renders, so it has to run anywhere.
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))

EXT = os.path.join(REPO, "extension", "src")
OUT = os.path.join(HERE, "popup-preview.html")
FIXTURE = os.path.join(HERE, "preview-fixture.js")
SHELL = os.path.join(HERE, "preview-shell.html")


def read(path):
    return io.open(path, encoding="utf-8").read()


# ---------------------------------------------------------------- css scoping

def split_blocks(css):
    """Yields (prelude, body, is_at_rule) for each top-level block."""
    out, depth, start = [], 0, 0
    i = 0
    while i < len(css):
        ch = css[i]
        if ch == "/" and css[i : i + 2] == "/*":
            end = css.index("*/", i) + 2
            if depth == 0:
                out.append(("comment", css[i:end]))
                start = end
            i = end
            continue
        if ch == "{":
            if depth == 0:
                prelude = css[start:i]
                body_start = i + 1
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                out.append(("rule", (prelude, css[body_start:i])))
                start = i + 1
        i += 1
    return out


def scope_selector(sel):
    parts = []
    for one in sel.split(","):
        one = one.strip()
        if not one:
            continue
        if one == "body":
            parts.append(".frame")
        elif one.startswith("body"):
            parts.append(".frame" + one[len("body"):])
        elif one == "*":
            parts.append(".frame *")
        elif one == ":root":
            parts.append('.frame[data-sky="light"], :root[data-sky="light"]')
        else:
            parts.append(".frame " + one)
    return ", ".join(parts)


def scope(css, dark=False):
    out = []
    for kind, payload in split_blocks(css):
        if kind == "comment":
            continue
        prelude, body = payload
        head = prelude.strip()

        if head.startswith("@media"):
            if "prefers-color-scheme: dark" in head:
                # Becomes an attribute, so both themes can sit on one page.
                inner = scope(body, dark=True)
                out.append(inner)
            elif "prefers-reduced-motion" in head:
                out.append(head + " {\n" + scope(body) + "\n}")
            else:
                out.append(head + " {\n" + scope(body) + "\n}")
            continue

        if head.startswith("@keyframes"):
            out.append(head + " {" + body + "}")
            continue

        if dark and head == ":root":
            out.append('.frame[data-sky="dark"], :root[data-sky="dark"] {' + body + "}")
            continue

        out.append(scope_selector(head) + " {" + body + "}")

    return "\n".join(out)


# ---------------------------------------------------------------- html + js

def body_of(html):
    start = html.index("<main")
    end = html.index("</main>") + len("</main>")
    main = html[start:end]
    fault = re.search(r'<p id="fault".*?</p>', html, re.S)
    return main + "\n" + (fault.group(0) if fault else "")


def main():
    css = read(EXT + r"\popup.css")
    html = read(EXT + r"\popup.html")
    js = read(EXT + r"\popup.js")

    scoped = scope(css)
    markup = body_of(html)
    fixture = read(FIXTURE)
    shell = read(SHELL)

    page = (
        shell.replace("/*__POPUP_CSS__*/", scoped)
        .replace("<!--__POPUP_HTML__-->", markup)
        .replace("/*__FIXTURE__*/", fixture)
        .replace("/*__POPUP_JS__*/", js)
    )

    # opened straight from disk there is no wrapper supplying a charset
    if "charset" not in page[:200]:
        page = '<meta charset="utf-8">' + chr(10) + page
    io.open(OUT, "w", encoding="utf-8", newline="").write(page)
    print(f"scoped {scoped.count('{')} rules, {len(scoped)} bytes of css")
    print(f"wrote {len(page)} bytes to {OUT}")


if __name__ == "__main__":
    sys.exit(main())
