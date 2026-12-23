#!/usr/bin/env python3
"""Format MIPS assembly, keeping string and char literals byte-for-byte."""

import re
import sys

INDENT = " " * 8
MNEMONIC_WIDTH = 7
COMMENT_COLUMN = 40
LABEL = re.compile(r"^((?:[A-Za-z_.$][\w.$]*|\d+):)\s*(.*)$")


def split_comment(line):
    quote = None
    i = 0
    while i < len(line):
        c = line[i]
        if quote:
            if c == "\\":
                i += 2
                continue
            if c == quote:
                quote = None
        elif c in "\"'":
            quote = c
        elif c == "#":
            return line[:i], line[i:]
        i += 1
    return line, None


def tokenize(code):
    tokens = []
    i = 0
    while i < len(code):
        c = code[i]
        if c.isspace():
            i += 1
        elif c in "\"'":
            quote = c
            j = i + 1
            while j < len(code):
                if code[j] == "\\":
                    j += 2
                elif code[j] == quote:
                    j += 1
                    break
                else:
                    j += 1
            tokens.append(code[i:j])
            i = j
        elif c in ",()":
            tokens.append(c)
            i += 1
        else:
            j = i
            while j < len(code) and not code[j].isspace() and code[j] not in ",()\"'":
                j += 1
            tokens.append(code[i:j])
            i = j
    return tokens


def join_tokens(tokens):
    code = ""
    previous = None
    for token in tokens:
        if not code:
            code = token
        elif token in ",()":
            code = code.rstrip() + token
        elif previous == "(":
            code += token
        else:
            code += " " + token
        previous = token
    return code


def render(text):
    tokens = tokenize(text)
    if not tokens:
        return ""
    mnemonic, operands = tokens[0], join_tokens(tokens[1:])
    if not operands:
        return mnemonic
    if operands.startswith("("):
        return mnemonic + operands
    if len(mnemonic) < MNEMONIC_WIDTH:
        return mnemonic.ljust(MNEMONIC_WIDTH) + operands
    return mnemonic + " " + operands


def format_line(line):
    line = line.rstrip()
    if not line:
        return ""

    code, comment = split_comment(line)
    stripped = code.strip()
    if not stripped:
        return line

    match = LABEL.match(stripped)
    if match:
        label, rest = match.groups()
        code = label if not rest else f"{label} {render(rest)}"
    else:
        code = INDENT + render(stripped)

    if not comment:
        return code
    return code + " " * max(1, COMMENT_COLUMN - len(code)) + comment


def main():
    sys.stdin.reconfigure(encoding="utf-8")
    sys.stdout.reconfigure(encoding="utf-8")
    lines = [format_line(line) for line in sys.stdin.read().splitlines()]
    formatted = "\n".join(lines).rstrip("\n")
    if formatted:
        sys.stdout.write(formatted + "\n")


if __name__ == "__main__":
    main()
