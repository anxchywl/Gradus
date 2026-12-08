from __future__ import annotations

import io
from collections.abc import Iterator

from pypdf import PdfReader
from pypdf.errors import PdfReadError

from app.domain.syllabus import DocumentEncryptedError


def pieces(content: bytes, *, maximum_pages: int) -> Iterator[str]:
    reader = PdfReader(io.BytesIO(content))
    if reader.is_encrypted:
        raise DocumentEncryptedError
    for page in reader.pages[:maximum_pages]:
        try:
            text = page.extract_text() or ""
        except (PdfReadError, ValueError, KeyError):
            # one unreadable page must not lose the rest of the document
            continue
        yield text
