from __future__ import annotations

import contextlib
import os
import resource
import sys
from collections.abc import Iterator
from pathlib import Path

from app.domain.syllabus import DocumentEncryptedError, DocumentKind

# an uncaught error exits with 1 and a signal with a negative code, so neither
# can be mistaken for one of these
ENCRYPTED = 3
NO_TEXT = 4


def limit_resources(*, cpu_seconds: int, memory_bytes: int) -> None:
    resource.setrlimit(resource.RLIMIT_CPU, (cpu_seconds, cpu_seconds + 1))
    # the service answers everyone else, so it goes first
    os.nice(10)
    # darwin does not enforce an address space limit
    if sys.platform == "linux":
        resource.setrlimit(resource.RLIMIT_AS, (memory_bytes, memory_bytes))
        # if the container still runs out, the kernel ends this process and not
        # the service; the limit above holds where this cannot be written
        with contextlib.suppress(OSError):
            Path("/proc/self/oom_score_adj").write_text("1000")


# each parser is imported on its own, since the other one is memory for nothing
def _pieces(content: bytes, kind: DocumentKind, maximum_pages: int) -> Iterator[str]:
    if kind is DocumentKind.pdf:
        from app.infrastructure.documents import pdf

        return pdf.pieces(content, maximum_pages=maximum_pages)

    from app.infrastructure.documents import word

    return word.pieces(content)


# a document that expands on extraction is capped by what it produces, not by
# the size it arrived as
def read_text(
    content: bytes, kind: DocumentKind, *, maximum_pages: int, maximum_characters: int
) -> str:
    kept: list[str] = []
    length = 0
    for piece in _pieces(content, kind, maximum_pages):
        kept.append(piece)
        length += len(piece)
        if length >= maximum_characters:
            break
    return "\n".join(kept)[:maximum_characters]


def main(arguments: list[str]) -> int:
    kind, pages, characters, cpu_seconds, memory_bytes = arguments
    limit_resources(cpu_seconds=int(cpu_seconds), memory_bytes=int(memory_bytes))
    try:
        text = read_text(
            sys.stdin.buffer.read(),
            DocumentKind(kind),
            maximum_pages=int(pages),
            maximum_characters=int(characters),
        )
    except DocumentEncryptedError:
        return ENCRYPTED
    if not text.strip():
        return NO_TEXT
    # a damaged font can yield half a surrogate pair, which has no utf-8 form
    sys.stdout.buffer.write(text.encode("utf-8", errors="replace"))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
