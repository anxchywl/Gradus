from __future__ import annotations

import io
import zipfile
from collections.abc import Iterator

import docx
from docx.table import Table
from docx.text.paragraph import Paragraph

DOCX_MAX_EXPANDED_BYTES = 20 * 1024 * 1024
DOCX_MAX_COMPRESSION_RATIO = 200


def pieces(content: bytes) -> Iterator[str]:
    source = io.BytesIO(content)
    _refuse_an_archive_that_expands(source)
    source.seek(0)
    # the assessment table is a table, so walking paragraphs alone would
    # drop the one part of the document this exists to read
    for block in _blocks(docx.Document(source)):
        text = (
            block.text
            if isinstance(block, Paragraph)
            else "\n".join(_row(row) for row in block.rows)
        )
        if text.strip():
            yield text


def _refuse_an_archive_that_expands(source: io.BytesIO) -> None:
    with zipfile.ZipFile(source) as archive:
        members = archive.infolist()
    if sum(member.file_size for member in members) > DOCX_MAX_EXPANDED_BYTES:
        raise zipfile.BadZipFile("Word archive exceeds the expanded size limit")
    if any(
        member.file_size > DOCX_MAX_COMPRESSION_RATIO * member.compress_size
        for member in members
    ):
        raise zipfile.BadZipFile("Word archive exceeds the compression ratio limit")


# a merged cell is reported once per grid column it spans, so a heading
# across six columns arrives six times; consecutive repeats are that, not
# content, and an empty cell carries nothing a reader needs
def _row(row: object) -> str:
    seen: list[str] = []
    for cell in row.cells:  # type: ignore[attr-defined]
        text = cell.text.strip()
        if not text or (seen and seen[-1] == text):
            continue
        seen.append(text)
    return " | ".join(seen)


# python-docx exposes paragraphs and tables separately, and a syllabus needs
# them interleaved in the order they were written
def _blocks(document: docx.document.Document) -> Iterator[Paragraph | Table]:
    for child in document.element.body.iterchildren():
        if child.tag.endswith("}p"):
            yield Paragraph(child, document)
        elif child.tag.endswith("}tbl"):
            yield Table(child, document)
