#!/usr/bin/env -S python3 -I
"""Fails when one Gherkin step text is used in more than one role.

Epic a-steps-text-means-one-thing-across-a-projects-scenarios; story tqt.1,
task tqt.1.1. Installed by the image at /usr/local/bin/check-gherkin-steps,
beside check-md-size.

A step text means one thing across a project's scenarios. Written once as a
precondition ("Given the image is built") and once as an outcome ("Then the
image is built"), it binds to one step definition in a runner such as
Cucumber, which then either sets the state up where it should check it, or
checks it where it should set it up. This finds those texts before a runner
does, or where no runner ever will.

Texts are compared as Cucumber's snippets would make them:

  - exact text, case and inner spacing included;
  - a string in "..." or '...' becomes {string}, a number inside it included;
  - a decimal becomes {float}, then an integer becomes {int};
  - a Scenario Outline is expanded first: each Examples row fills in its
    <placeholders>, as Cucumber does before matching.

And, But, E, Mas and * take the role of the step before them. As in
Cucumber's pickles, a scenario runs after its Background, so a scenario that
opens with And takes the role of the Background's last step; a Background's
own steps keep their roles. One text
that carries a Data Table in one place and none, or a Doc String, in another
is a conflict too: one step definition cannot take both.

Input:
  check-gherkin-steps FILE...   those files
  check-gherkin-steps           every *.feature tracked by git in the
                                repository it is run from, naming that tree
  check-gherkin-steps -         Gherkin on standard input, split into sources
                                by "# source: <label>" lines

Exit status: 0 no text has more than one role, 1 at least one does, 2 it could
not read what it was given. It always says how much it read: a check that
passes over nothing must not look like one that passed.

It runs under any Python 3.11 or later and needs nothing beyond the standard
library: the core image declares Debian's python3-minimal, and the python
stack replaces /usr/bin/python3 with its own interpreter.
"""

from __future__ import annotations

import re
import subprocess
import sys
from dataclasses import dataclass

ME = "check-gherkin-steps"

GIVEN, WHEN, THEN = "Given", "When", "Then"
ROLES = {
    "Given": GIVEN, "Dado": GIVEN, "Dada": GIVEN, "Dados": GIVEN, "Dadas": GIVEN,
    "When": WHEN, "Quando": WHEN,
    "Then": THEN, "Então": THEN, "Entao": THEN,
}
CONJUNCTIONS = {"And", "But", "E", "Mas", "*"}

BACKGROUND = ("Background", "Contexto", "Cenário de Fundo", "Cenario de Fundo", "Fundo")
OUTLINE = (
    "Scenario Outline", "Scenario Template",
    "Esquema do Cenário", "Esquema do Cenario",
    "Delineação do Cenário", "Delineacao do Cenario",
)
SCENARIO = ("Scenario", "Example", "Cenário", "Cenario", "Exemplo")
EXAMPLES = ("Examples", "Scenarios", "Exemplos", "Cenários", "Cenarios")
# Headings that end a scenario without starting one.
OTHER = ("Feature", "Business Need", "Ability", "Rule",
         "Funcionalidade", "Característica", "Caracteristica", "Regra")

NO_ARGUMENT, TABLE, DOC_STRING = "no argument", "a Data Table", "a Doc String"

STRING = re.compile(r'"[^"]*"|\'[^\']*\'')
FLOAT = re.compile(r"-?\d*\.\d+")
INT = re.compile(r"-?\d+")
PLACEHOLDER = re.compile(r"<([^<>]+)>")


def heading(line: str, words: tuple[str, ...]) -> bool:
    return any(line.startswith(w + ":") for w in words)


def normalise(text: str) -> str:
    text = STRING.sub("{string}", text)
    text = FLOAT.sub("{float}", text)
    return INT.sub("{int}", text)


@dataclass
class Step:
    text: str
    role: str
    argument: str
    where: str


@dataclass
class Pending:
    """A step whose role is known and whose argument is not yet."""
    text: str
    role: str
    line: int
    argument: str = NO_ARGUMENT


def cells(line: str) -> list[str]:
    return [c.strip() for c in line.strip().strip("|").split("|")]


def parse(label: str, lines: list[str], numbered: bool) -> list[Step]:
    """Every step of one source, Outlines expanded, in order."""
    steps: list[Step] = []
    block: list[Pending] = []   # the steps of the current scenario or Background
    outline = False             # whether the current block is an Outline
    examples: list[list[str]] = []  # the current Examples table, header first
    previous: str | None = None
    background_role: str | None = None  # the role a scenario starts from
    in_background = False
    fence: str | None = None    # the Doc String delimiter we are inside, if any
    last: Pending | None = None  # the step a table or Doc String belongs to

    def where(n: int) -> str:
        return f"{label}:{n}" if numbered else label

    def close_examples() -> None:
        nonlocal examples
        if len(examples) > 1:
            header = examples[0]
            for row in examples[1:]:
                values = dict(zip(header, row))
                for p in block:
                    filled = PLACEHOLDER.sub(lambda m: values.get(m.group(1), m.group(0)), p.text)
                    steps.append(Step(normalise(filled), p.role, p.argument, where(p.line)))
        examples = []

    def close_block() -> None:
        nonlocal block, outline
        close_examples()
        if not outline:
            steps.extend(Step(normalise(p.text), p.role, p.argument, where(p.line)) for p in block)
        block, outline = [], False

    in_examples = False
    for n, raw in enumerate(lines, start=1):
        line = raw.strip()
        if fence is not None:
            if line.startswith(fence):
                fence = None
            continue
        if line.startswith('"""') or line.startswith("```"):
            fence = line[:3]
            if last is not None:
                last.argument = DOC_STRING
            continue
        if not line or line.startswith("#") or line.startswith("@"):
            continue
        if line.startswith("|"):
            if in_examples:
                examples.append(cells(line))
            elif last is not None:
                last.argument = TABLE
            continue
        if heading(line, EXAMPLES):
            close_examples()
            in_examples, last = True, None
            continue
        if heading(line, BACKGROUND) or heading(line, OUTLINE) or heading(line, SCENARIO) or heading(line, OTHER):
            if in_background:
                background_role = previous
            close_block()
            outline = heading(line, OUTLINE)
            in_background = heading(line, BACKGROUND)
            if heading(line, ("Feature", "Funcionalidade", "Característica", "Caracteristica")):
                background_role = None
            previous = None if in_background else background_role
            in_examples, last = False, None
            continue
        word, _, rest = line.partition(" ")
        if word in ROLES or word in CONJUNCTIONS:
            role = ROLES.get(word, previous) or "a conjunction with no step before it"
            previous = role
            last = Pending(rest.strip(), role, n)
            block.append(last)
            in_examples = False
            continue
        last = None  # a description line: nothing after it is a step's argument
    close_block()
    return steps


def sources_from_stdin() -> list[tuple[str, list[str]]]:
    sources: list[tuple[str, list[str]]] = []
    label, lines = "standard input", []
    for raw in sys.stdin.read().splitlines():
        m = re.match(r"\s*#\s*source:\s*(.+?)\s*$", raw)
        if m:
            if lines:
                sources.append((label, lines))
            label, lines = m.group(1), []
        else:
            lines.append(raw)
    if lines:
        sources.append((label, lines))
    return sources


def read(path: str) -> list[str]:
    with open(path, encoding="utf-8") as f:
        return f.read().splitlines()


def main(argv: list[str]) -> int:
    numbered = True
    if argv == ["-"]:
        numbered = False
        sources = sources_from_stdin()
        if not sources:
            print(f"{ME}: no Gherkin on standard input, so nothing to check.")
            return 0
    elif argv:
        try:
            sources = [(p, read(p)) for p in argv]
        except OSError as e:
            print(f"{ME}: cannot read {e.filename}: {e.strerror}", file=sys.stderr)
            return 2
    else:
        try:
            root = subprocess.run(["git", "rev-parse", "--show-toplevel"], check=True,
                                  capture_output=True, text=True).stdout.strip()
            listed = subprocess.run(["git", "ls-files", "-z", "--", "*.feature"], cwd=root, check=True,
                                    capture_output=True, text=True).stdout
        except (OSError, subprocess.CalledProcessError):
            print(f"{ME}: not inside a git repository, and no file given: run it in one, or name the files.",
                  file=sys.stderr)
            return 2
        paths = [p for p in listed.split("\0") if p]
        if not paths:
            print(f"{ME}: no .feature file tracked in {root}, so nothing to check.")
            return 0
        print(f"{ME}: read {len(paths)} .feature file(s) tracked in {root}")
        sources = [(p, read(f"{root}/{p}")) for p in paths]

    steps = [s for label, lines in sources for s in parse(label, lines, numbered)]

    by_text: dict[str, list[Step]] = {}
    for s in steps:
        by_text.setdefault(s.text, []).append(s)

    conflicts = 0
    for text, uses in by_text.items():
        roles = {s.role for s in uses}
        arguments = {s.argument for s in uses}
        if len(roles) < 2 and len(arguments) < 2:
            continue
        conflicts += 1
        print(f'FAIL "{text}" is used in more than one way:')
        if len(roles) > 1:
            for role in sorted(roles):
                print(f"     as {role} at " + ", ".join(s.where for s in uses if s.role == role))
        if len(arguments) > 1:
            for argument in sorted(arguments):
                print(f"     with {argument} at " + ", ".join(s.where for s in uses if s.argument == argument))

    summary = f"{len(steps)} step(s) in {len(sources)} source(s)"
    if conflicts:
        print(f"{ME}: {conflicts} step text(s) used in more than one role, in {summary}. "
              "Reword one side so each text means one thing.", file=sys.stderr)
        return 1
    print(f"{ME}: {summary}, no text used in more than one role.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
