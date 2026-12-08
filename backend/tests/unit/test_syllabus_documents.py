from __future__ import annotations

import asyncio
import io
import sys
import time
from zipfile import BadZipFile, ZipFile, ZipInfo

import pytest

from app.domain.errors import ServiceBusyError
from app.domain.syllabus import (
    DocumentEncryptedError,
    DocumentHasNoTextError,
    DocumentKind,
    DocumentUnreadableError,
)
from app.infrastructure.documents import word, worker
from app.infrastructure.documents.reader import ReaderLimits, SyllabusDocumentReader
from tests.syllabus_fixtures import (
    blank_pdf,
    empty_docx,
    encrypted_pdf,
    syllabus_docx,
    text_pdf,
)


def _reader(**overrides: float) -> SyllabusDocumentReader:
    limits = {
        "maximum_pages": 60,
        "maximum_characters": 120_000,
        "cpu_seconds": 5,
        "wall_seconds": 20.0,
        "memory_bytes": 128 * 1024 * 1024,
        "processes": 1,
        "queue": 7,
        "queue_seconds": 20.0,
    }
    return SyllabusDocumentReader(ReaderLimits(**{**limits, **overrides}))  # type: ignore[arg-type]


# stands in for a parser that never ends, eats memory or dies
def _running(
    monkeypatch: pytest.MonkeyPatch, reader: SyllabusDocumentReader, code: str
) -> SyllabusDocumentReader:
    monkeypatch.setattr(reader, "_command", lambda kind: [sys.executable, "-c", code])
    return reader


async def test_text_is_read_out_of_a_pdf() -> None:
    text = await _reader().read(text_pdf("Midterm 40 percent"), DocumentKind.pdf)

    assert "Midterm 40 percent" in text


async def test_a_password_protected_document_is_refused() -> None:
    with pytest.raises(DocumentEncryptedError):
        await _reader().read(encrypted_pdf(), DocumentKind.pdf)


async def test_a_document_with_no_text_layer_is_refused() -> None:
    # a scan reaches here as pages with no text, and there is no OCR
    with pytest.raises(DocumentHasNoTextError):
        await _reader().read(blank_pdf(), DocumentKind.pdf)


async def test_a_file_that_only_claims_to_be_a_pdf_is_refused() -> None:
    with pytest.raises(DocumentUnreadableError):
        await _reader().read(b"%PDF-1.4\nnot really a document", DocumentKind.pdf)


async def test_extracted_text_is_capped() -> None:
    capped = await _reader(maximum_characters=10).read(
        text_pdf("a considerably longer syllabus than ten characters"),
        DocumentKind.pdf,
    )

    assert len(capped) == 10


async def test_text_is_read_out_of_a_word_document() -> None:
    content = syllabus_docx(["MATH 162 Calculus II", "Credits (ECTS): 8 ECTS"])

    text = await _reader().read(content, DocumentKind.docx)

    assert "MATH 162 Calculus II" in text
    assert "Credits (ECTS): 8 ECTS" in text


@pytest.mark.parametrize(
    "sizes",
    [
        pytest.param([(11 * 1024 * 1024, 100_000)] * 2, id="expanded total"),
        pytest.param([(210_000, 1_000)], id="member compression ratio"),
        pytest.param([(1, 0)], id="nonempty member without compressed bytes"),
    ],
)
def test_a_word_archive_over_its_limits_is_refused_before_parsing(
    monkeypatch: pytest.MonkeyPatch,
    sizes: list[tuple[int, int]],
) -> None:
    content = syllabus_docx(["Course syllabus"])
    members = []
    for index, (file_size, compress_size) in enumerate(sizes):
        member = ZipInfo(f"part-{index}.xml")
        member.file_size = file_size
        member.compress_size = compress_size
        members.append(member)

    def unexpected_parse(*args: object, **kwargs: object) -> None:
        pytest.fail("an archive outside the limits reached the Word parser")

    monkeypatch.setattr(ZipFile, "infolist", lambda archive: members)
    monkeypatch.setattr(
        "app.infrastructure.documents.word.docx.Document", unexpected_parse
    )

    with pytest.raises(BadZipFile):
        list(word.pieces(content))


async def test_the_assessment_table_of_a_word_document_survives() -> None:
    content = syllabus_docx(
        ["Course syllabus"],
        rows=[("Activity", "Weighting"), ("Midterm", "40%"), ("Final", "60%")],
    )

    text = await _reader().read(content, DocumentKind.docx)

    # walking paragraphs alone would drop the one table the import exists to read
    assert "Midterm" in text
    assert "40%" in text
    assert "Final" in text
    assert "60%" in text


async def test_a_word_document_keeps_its_rows_together() -> None:
    content = syllabus_docx([], rows=[("Midterm", "40%"), ("Final", "60%")])

    text = await _reader().read(content, DocumentKind.docx)

    # a name separated from its weight is what turns a table into noise
    assert "Midterm | 40%" in text
    assert "Final | 60%" in text


async def test_a_word_document_with_nothing_in_it_is_refused() -> None:
    with pytest.raises(DocumentHasNoTextError):
        await _reader().read(empty_docx(), DocumentKind.docx)


async def test_bytes_that_are_a_zip_but_not_a_word_document_are_refused() -> None:
    with pytest.raises(DocumentUnreadableError):
        await _reader().read(b"PK\x03\x04 not really a docx", DocumentKind.docx)


async def test_extracted_text_of_a_word_document_is_capped() -> None:
    content = syllabus_docx(["x" * 500 for _ in range(20)])

    text = await _reader(maximum_characters=1_000).read(content, DocumentKind.docx)

    assert len(text) == 1_000


async def test_a_merged_cell_is_not_repeated_once_per_column() -> None:
    content = syllabus_docx([], rows=[("Midterm", "Midterm"), ("Final", "60%")])

    text = await _reader().read(content, DocumentKind.docx)

    # a heading merged across columns arrives once per column it spans, and
    # repeating it wastes the tokens the document is read with
    assert "Midterm | Midterm" not in text
    assert "Final | 60%" in text


async def test_an_empty_cell_carries_nothing_and_is_dropped() -> None:
    content = syllabus_docx([], rows=[("Homework", "")])

    text = await _reader().read(content, DocumentKind.docx)

    assert "Homework" in text
    assert "Homework |" not in text


async def test_a_parser_that_never_ends_is_stopped(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    reader = _running(
        monkeypatch, _reader(wall_seconds=0.5), "import time; time.sleep(60)"
    )
    started = time.monotonic()

    with pytest.raises(DocumentUnreadableError):
        await reader.read(b"", DocumentKind.pdf)

    assert time.monotonic() - started < 10


async def test_a_parser_that_burns_the_processor_is_stopped(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    code = (
        "from app.infrastructure.documents.worker import limit_resources\n"
        "limit_resources(cpu_seconds=1, memory_bytes=134217728)\n"
        "while True: pass"
    )
    reader = _running(monkeypatch, _reader(), code)

    with pytest.raises(DocumentUnreadableError):
        await reader.read(b"", DocumentKind.pdf)


@pytest.mark.skipif(sys.platform != "linux", reason="darwin has no such limit")
async def test_a_parser_that_eats_memory_is_stopped(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    code = (
        "from app.infrastructure.documents.worker import limit_resources\n"
        "limit_resources(cpu_seconds=5, memory_bytes=134217728)\n"
        "bytearray(512 * 1024 * 1024)"
    )
    reader = _running(monkeypatch, _reader(), code)

    with pytest.raises(DocumentUnreadableError):
        await reader.read(b"", DocumentKind.pdf)


async def test_a_parser_sees_no_secret(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("SYLLABUS_API_KEY", "a-model-key")
    code = "import os; print(os.environ.get('SYLLABUS_API_KEY'))"
    reader = _running(monkeypatch, _reader(), code)

    assert (await reader.read(b"", DocumentKind.pdf)).strip() == "None"


async def test_a_document_past_the_queue_is_told_to_try_again(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    reader = _running(
        monkeypatch,
        _reader(queue=1, queue_seconds=0.2, wall_seconds=1.0),
        "import time; time.sleep(60)",
    )

    outcomes = await asyncio.gather(
        *(reader.read(b"", DocumentKind.pdf) for _ in range(3)),
        return_exceptions=True,
    )

    # the first is stopped, the second waits too long, the third finds no place
    assert isinstance(outcomes[0], DocumentUnreadableError)
    assert isinstance(outcomes[1], ServiceBusyError)
    assert isinstance(outcomes[2], ServiceBusyError)
    with pytest.raises(DocumentUnreadableError):
        await reader.read(b"", DocumentKind.pdf)


async def test_a_cancelled_import_leaves_no_parser_and_frees_its_turn(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    reader = _running(monkeypatch, _reader(), "import time; time.sleep(60)")
    abandoned = asyncio.create_task(reader.read(b"", DocumentKind.pdf))
    await asyncio.sleep(0.3)
    abandoned.cancel()
    with pytest.raises(asyncio.CancelledError):
        await abandoned

    monkeypatch.undo()
    text = await reader.read(text_pdf("Midterm 40 percent"), DocumentKind.pdf)

    assert "Midterm" in text


# the reader runs this in another process, where coverage does not look
@pytest.mark.parametrize(
    ("content", "kind", "code"),
    [
        (text_pdf("Midterm 40 percent"), DocumentKind.pdf, 0),
        (syllabus_docx(["Midterm"]), DocumentKind.docx, 0),
        (encrypted_pdf(), DocumentKind.pdf, worker.ENCRYPTED),
        (blank_pdf(), DocumentKind.pdf, worker.NO_TEXT),
    ],
)
def test_the_worker_answers_with_its_code(
    monkeypatch: pytest.MonkeyPatch, content: bytes, kind: DocumentKind, code: int
) -> None:
    written = io.BytesIO()
    monkeypatch.setattr(worker, "limit_resources", lambda **_: None)
    monkeypatch.setattr(sys, "stdin", io.TextIOWrapper(io.BytesIO(content)))
    monkeypatch.setattr(sys, "stdout", io.TextIOWrapper(written))

    assert worker.main([kind.value, "60", "1000", "5", "0"]) == code
    assert (b"Midterm" in written.getvalue()) == (code == 0)
