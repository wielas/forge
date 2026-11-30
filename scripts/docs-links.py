"""Check local file destinations in the working Markdown documents."""

import re
import sys
from html import unescape
from pathlib import Path
from urllib.parse import unquote, urlsplit


# Discard examples, keeping link labels containing inline code recognizable.
FENCE = re.compile(r"^ {0,3}(`{3,}|~{3,})")
CODE = re.compile(r"(?<!`)(`+)(?!`)(?:(?!\1(?!`))[\s\S])*?\1(?!`)")
# Inline links/images and reference definitions. The bare destination ends at
# whitespace or at the first unbalanced closing parenthesis.
DESTINATION = re.compile(
    r"(?:\]\(\s*|^ {0,3}\[(?!\^)(?:\\.|[^\]\n])+\]:\s*)"
    r"(?=<([^<>\n]*)>|((?:\\.|[^\s<>])+))", re.MULTILINE
)


def prose(markdown):
    fence = ""
    lines = []
    for line in markdown.splitlines(keepends=True):
        marker = FENCE.match(line)
        if fence:
            if marker and marker[1].startswith(fence) and not line[marker.end():].strip():
                fence = ""
        elif marker:
            fence = marker[1]
        else:
            lines.append(line)
            continue
        lines.append("\n")
    return CODE.sub("code", re.sub(r"<!--.*?-->", "", "".join(lines), flags=re.DOTALL))


def bare_destination(text):
    depth = 0
    for token in re.finditer(r"\\.|[()]", text):
        if token[0] == "(":
            depth += 1
        elif token[0] == ")":
            if depth == 0:
                return text[:token.start()]
            depth -= 1
    return text


def missing_links(source):
    for match in DESTINATION.finditer(prose(source.read_text(encoding="utf-8"))):
        raw = match[1] if match[1] is not None else bare_destination(match[2])
        url = urlsplit(unescape(re.sub(r"\\([^\w\s])", r"\1", raw)))
        if url.scheme or url.netloc or not url.path or url.path.startswith("/"):
            continue
        if not (source.parent / unquote(url.path)).exists():
            yield f"{source}: {raw}"


if __name__ == "__main__":
    missing = [link for name in sys.argv[1:] for link in missing_links(Path(name))]
    for link in missing:
        print(link)
    sys.exit(bool(missing))
