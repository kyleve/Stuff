"""Local links and anchors in repository guidance. No renderer or network."""

import html
import re
import unicodedata

from Tools.Agents.skills import HEADER


def _blank(match):
    return re.sub(r"[^\n]", " ", match[0])


def _prose(content):
    content = HEADER.sub(_blank, content)
    content = re.sub(r"<!--.*?-->", _blank, content, flags=re.DOTALL)
    fence = None
    for line in content.splitlines(keepends=True):
        marker = re.match(r" {0,3}(`{3,}|~{3,})(.*)", line)
        if fence:
            if marker and marker[1].startswith(fence) and not marker[2].strip():
                fence = None
        elif marker:
            fence = marker[1]
        else:
            yield line
            continue
        yield "\n"


def _inline(text, start):
    while start < len(text) and text[start].isspace():
        start += 1
    if text.startswith("<", start):
        closing = text.find(">", start + 1)
        if closing == -1:
            return None, start
        target = text[start + 1 : closing]
        end = closing + 1
    else:
        depth = 0
        end = start
        while end < len(text):
            char = text[end]
            if char == "\\":
                end += 2
                continue
            if depth == 0 and (char == ")" or char.isspace()):
                break
            depth += (char == "(") - (char == ")")
            end += 1
        target = text[start:end]
    ending = re.match(r"""\s*(?:(?:"[^"]*"|'[^']*'|\([^)]*\))\s*)?\)""", text[end:])
    return (target, end + ending.end()) if ending else (None, end)


def _label(text):
    return " ".join(text.lower().split())


def links(content):
    prose = "".join(_prose(content))
    prose = re.sub(r"(`+)(?!`).*?\1(?!`)", _blank, prose, flags=re.DOTALL)
    references = {}

    def definition(match):
        references[_label(match[1])] = match[2].removeprefix("<").removesuffix(">")
        return _blank(match)

    prose = re.sub(
        r"^ {0,3}\[([^\]\n]+)\]:[ \t]*(<[^>]*>|\S+).*$",
        definition,
        prose,
        flags=re.MULTILINE,
    )
    pattern = re.compile(r"!?\[((?:\\.|[^\\\[\]]|\[[^\]]*\])*)\]")
    offset = 0
    while label := pattern.search(prose, offset):
        offset = label.end()
        if prose.startswith("(", offset):
            target, offset = _inline(prose, offset + 1)
        else:
            key = label[1]
            if prose.startswith("[", offset) and (end := prose.find("]", offset)) != -1:
                key = prose[offset + 1 : end] or key
                offset = end + 1
            target = references.get(_label(key))
        if target is not None:
            target = html.unescape(re.sub(r"\\([^\w]|_)", r"\1", target))
            yield prose.count("\n", 0, label.start()) + 1, target


def anchors(content):
    found = set()
    previous = ""
    prose = "".join(_prose(content))
    for line in prose.splitlines():
        match = re.match(
            r" {0,3}#{1,6}[ \t]+(.+?)(?:[ \t]+#+)?[ \t]*$", line.rstrip("\r\n")
        )
        heading = match[1] if match else None
        if re.fullmatch(r" {0,3}(?:=+|-+)\s*", line):
            heading = previous.strip()
        if heading:
            heading = re.sub(r"\[([^\]]+)\]\([^)]*\)", r"\1", heading)
            title = html.unescape(re.sub(r"<[^>]*>", "", heading)).lower()
            slug = "".join(
                "-" if char.isspace() else char
                for char in title
                if char in "_-"
                or char.isspace()
                or unicodedata.category(char)[0] in "LMN"
            )
            anchor = slug
            index = 0
            while anchor in found:
                index += 1
                anchor = f"{slug}-{index}"
            found.add(anchor)
        previous = line
    for anchor in re.findall(
        r"""<[a-z][^>]*\s(?:id|name)=["']([^"']+)["'][^>]*>""", prose, re.I
    ):
        found.add(html.unescape(anchor))
    return found
