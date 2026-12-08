from __future__ import annotations

import asyncio
import sys
from asyncio.subprocess import DEVNULL, PIPE
from dataclasses import dataclass
from pathlib import Path

from app.domain.errors import ServiceBusyError
from app.domain.syllabus import (
    DocumentEncryptedError,
    DocumentHasNoTextError,
    DocumentKind,
    DocumentUnreadableError,
)
from app.infrastructure.documents import worker

BACKEND = Path(__file__).parents[3]


@dataclass(frozen=True, slots=True)
class ReaderLimits:
    maximum_pages: int
    maximum_characters: int
    cpu_seconds: int
    wall_seconds: float
    memory_bytes: int
    processes: int
    queue: int
    queue_seconds: float


# a parser can be made to loop or to allocate without end, and a thread cannot
# be stopped, so every document is read in a process that can
class SyllabusDocumentReader:
    def __init__(self, limits: ReaderLimits) -> None:
        self._limits = limits
        self._turns = asyncio.Semaphore(limits.processes)
        self._waiting = 0

    async def read(self, content: bytes, kind: DocumentKind) -> str:
        await self._take_a_turn()
        try:
            code, output = await self._run(self._command(kind), content)
        finally:
            self._turns.release()

        if code == worker.ENCRYPTED:
            raise DocumentEncryptedError(
                "document_encrypted",
                "The file is password protected.",
            )
        if code == worker.NO_TEXT:
            raise DocumentHasNoTextError(
                "document_has_no_text",
                "The file has no text to read; a scan cannot be imported.",
            )
        if code != 0:
            raise DocumentUnreadableError(
                "document_unreadable",
                "The file could not be read.",
            )
        return output.decode()

    async def _take_a_turn(self) -> None:
        if self._turns.locked() and self._waiting >= self._limits.queue:
            raise self._busy()
        self._waiting += 1
        try:
            async with asyncio.timeout(self._limits.queue_seconds):
                await self._turns.acquire()
        except TimeoutError as error:
            raise self._busy() from error
        finally:
            self._waiting -= 1

    def _busy(self) -> ServiceBusyError:
        return ServiceBusyError(
            "service_busy",
            "Too many imports at once. Try again shortly.",
            headers={"Retry-After": "5"},
        )

    def _command(self, kind: DocumentKind) -> list[str]:
        limits = self._limits
        return [
            sys.executable,
            "-m",
            worker.__name__,
            kind.value,
            str(limits.maximum_pages),
            str(limits.maximum_characters),
            str(limits.cpu_seconds),
            str(limits.memory_bytes),
        ]

    async def _run(
        self, command: list[str], content: bytes
    ) -> tuple[int | None, bytes]:
        # no environment, because the model key is in it; no error stream,
        # because a parser quotes the document in its errors
        process = await asyncio.create_subprocess_exec(
            *command, cwd=BACKEND, env={}, stdin=PIPE, stdout=PIPE, stderr=DEVNULL
        )
        try:
            async with asyncio.timeout(self._limits.wall_seconds):
                output, _ = await process.communicate(content)
        except TimeoutError:
            return None, b""
        finally:
            # also reached when the caller is cancelled
            if process.returncode is None:
                process.kill()
                await process.wait()
        return process.returncode, output
