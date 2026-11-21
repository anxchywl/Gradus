from __future__ import annotations

import time
from collections import OrderedDict, deque
from collections.abc import Iterator
from contextlib import contextmanager

from app.domain.errors import ServiceBusyError
from app.domain.syllabus import RateLimitedError, SyllabusDraft


# one process, one replica. a second replica would double the allowance, so
# scaling horizontally means moving this to a shared store first
class InMemoryRateLimiter:
    def __init__(self, *, allowance: int, window_seconds: float) -> None:
        self._allowance = allowance
        self._window = window_seconds
        self._seen: OrderedDict[str, deque[float]] = OrderedDict()
        # bounded so a stream of distinct subjects cannot grow this without end
        self._maximum_keys = 10_000

    async def claim(self, key: str) -> None:
        try:
            self._claim(key, time.monotonic())
        except RateLimitedError:
            raise
        except Exception as error:
            # a limiter that cannot decide refuses; one that fails open is absent
            raise RateLimitedError(
                "rate_limited",
                "Too many requests. Try again shortly.",
            ) from error

    def _discard_expired(self, attempts: deque[float], now: float) -> None:
        while attempts and now - attempts[0] > self._window:
            attempts.popleft()

    def _claim(self, key: str, now: float) -> None:
        attempts = self._seen.get(key)
        if attempts is None:
            attempts = deque()
            self._seen[key] = attempts
        self._discard_expired(attempts, now)
        if len(attempts) >= self._allowance:
            raise RateLimitedError(
                "rate_limited",
                "Too many requests. Try again shortly.",
            )
        attempts.append(now)
        self._seen.move_to_end(key)
        while len(self._seen) > self._maximum_keys:
            self._seen.popitem(last=False)


class InMemoryExtractionBudget(InMemoryRateLimiter):
    def __init__(
        self, *, allowance: int, shared_allowance: int, window_seconds: float
    ) -> None:
        super().__init__(allowance=allowance, window_seconds=window_seconds)
        self._shared_allowance = shared_allowance
        self._maximum_keys = shared_allowance
        self._shared_attempts: deque[float] = deque()

    async def check_global(self) -> None:
        self._check_global(time.monotonic())

    def _check_global(self, now: float) -> None:
        self._discard_expired(self._shared_attempts, now)
        if len(self._shared_attempts) >= self._shared_allowance:
            raise RateLimitedError(
                "daily_budget_exhausted",
                "The shared daily syllabus extraction budget is exhausted.",
            )

    def _claim(self, key: str, now: float) -> None:
        self._check_global(now)
        try:
            super()._claim(key, now)
        except RateLimitedError as error:
            raise RateLimitedError(
                "daily_limit",
                "Daily syllabus import limit reached. Try again tomorrow.",
            ) from error
        self._shared_attempts.append(now)


# an upload stays in memory until it is answered, so a count of them is a bound
# on memory. nothing waits here: a caller that waited would hold a connection
class UploadSlots:
    def __init__(self, maximum: int) -> None:
        self._free = maximum

    @contextmanager
    def hold(self) -> Iterator[None]:
        if self._free <= 0:
            raise ServiceBusyError(
                "service_busy",
                "Too many imports at once. Try again shortly.",
                headers={"Retry-After": "5"},
            )
        self._free -= 1
        try:
            yield
        finally:
            self._free += 1


# a retried upload must not be paid for twice; this survives a retry, not a
# restart, and never becomes a claim that the endpoint is idempotent
class InMemoryDraftStore:
    def __init__(self, *, maximum_entries: int, ttl_seconds: float) -> None:
        self._maximum_entries = maximum_entries
        self._ttl = ttl_seconds
        self._entries: OrderedDict[str, tuple[float, SyllabusDraft]] = OrderedDict()

    async def remembered(self, key: str) -> SyllabusDraft | None:
        entry = self._entries.get(key)
        if entry is None:
            return None
        stored_at, draft = entry
        if time.monotonic() - stored_at > self._ttl:
            del self._entries[key]
            return None
        self._entries.move_to_end(key)
        return draft

    async def remember(self, key: str, draft: SyllabusDraft) -> None:
        self._entries[key] = (time.monotonic(), draft)
        self._entries.move_to_end(key)
        while len(self._entries) > self._maximum_entries:
            self._entries.popitem(last=False)
