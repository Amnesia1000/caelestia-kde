#!/usr/bin/env python3
"""Unit tests for AI-generated label detection."""

from __future__ import annotations

import contextlib
import io
import json
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import pr_ai_detection

LABEL = pr_ai_detection.LABEL


class FakeLabelClient:
    def __init__(self, labels: set[str] | None = None) -> None:
        self._labels = labels or set()
        self.added: list[tuple[int, str]] = []

    def labels(self, number: int) -> set[str]:
        return set(self._labels)

    def add_label(self, number: int, label: str) -> None:
        self.added.append((number, label))
        self._labels.add(label)


class FakeModel:
    def __init__(self, is_ai: bool) -> None:
        self.is_ai = is_ai
        self.seen: list[str] = []

    def classify(self, text: str) -> bool:
        self.seen.append(text)
        return self.is_ai


def quiet_sync(client: FakeLabelClient, model: FakeModel, number: int, title: str, body: str) -> bool:
    with contextlib.redirect_stdout(io.StringIO()):
        return pr_ai_detection.sync_pull(client, model, number, title, body)


def write_event(directory: str, payload: dict) -> Path:
    event = Path(directory) / "event.json"
    event.write_text(json.dumps(payload), encoding="utf-8")
    return event


class VerdictParsingTests(unittest.TestCase):
    def test_true_flag_is_read(self) -> None:
        response = {"choices": [{"message": {"content": '{"reasoning": "x", "is_ai_generated": true}'}}]}
        self.assertTrue(pr_ai_detection.parse_verdict(response))

    def test_false_flag_is_read(self) -> None:
        response = {"choices": [{"message": {"content": '{"reasoning": "x", "is_ai_generated": false}'}}]}
        self.assertFalse(pr_ai_detection.parse_verdict(response))

    def test_unparseable_content_is_not_flagged(self) -> None:
        self.assertFalse(pr_ai_detection.parse_verdict({"choices": [{"message": {"content": "not json"}}]}))
        self.assertFalse(pr_ai_detection.parse_verdict({}))

    def test_title_and_body_are_combined_without_empty_sections(self) -> None:
        self.assertEqual("fix: thing\n\nSome body", pr_ai_detection.title_and_body("fix: thing", "Some body"))
        self.assertEqual("fix: thing", pr_ai_detection.title_and_body("fix: thing", "   "))

    def test_json_object_body_is_decoded(self) -> None:
        self.assertEqual({"choices": []}, pr_ai_detection.decode_response('{"choices": []}'))

    def test_retired_models_body_is_reported_as_a_runtime_error(self) -> None:
        with self.assertRaises(RuntimeError) as raised:
            pr_ai_detection.decode_response("OK\r\n")
        self.assertIn("retired", str(raised.exception))

    def test_non_json_body_is_reported_as_a_runtime_error(self) -> None:
        for body in ("", "not-json", "<html>unavailable</html>", "[1, 2]"):
            with self.subTest(body=body):
                with self.assertRaises(RuntimeError):
                    pr_ai_detection.decode_response(body)


class EventSubjectTests(unittest.TestCase):
    def test_pull_request_uses_title_and_body(self) -> None:
        subject = pr_ai_detection.event_subject(
            {"pull_request": {"number": 4, "title": "fix: thing", "body": "Body"}}
        )
        self.assertEqual((4, "fix: thing", "Body"), subject)

    def test_issue_uses_title_and_body(self) -> None:
        subject = pr_ai_detection.event_subject({"issue": {"number": 8, "title": "Crash", "body": "Steps"}})
        self.assertEqual((8, "Crash", "Steps"), subject)

    def test_comment_uses_the_comment_body(self) -> None:
        subject = pr_ai_detection.event_subject(
            {"issue": {"number": 8, "title": "Crash", "body": "Steps"}, "comment": {"body": "same here"}}
        )
        self.assertEqual((8, "", "same here"), subject)

    def test_bot_events_are_skipped(self) -> None:
        with self.assertRaises(pr_ai_detection.SkipDetection):
            pr_ai_detection.event_subject(
                {"sender": {"type": "Bot"}, "issue": {"number": 8, "title": "Crash", "body": "Steps"}}
            )


class FailingModel:
    def classify(self, text: str) -> bool:
        raise RuntimeError("model endpoint returned a non-JSON response: 'nope'")


class MainTests(unittest.TestCase):
    def test_missing_endpoint_does_not_fail_the_run(self) -> None:
        client = FakeLabelClient()
        with tempfile.TemporaryDirectory() as tmp:
            event = write_event(tmp, {"pull_request": {"number": 7, "title": "feat: thing", "body": "Body"}})
            with (
                mock.patch.object(pr_ai_detection, "GitHub", return_value=client),
                mock.patch.object(pr_ai_detection, "ChatCompletions") as model,
                contextlib.redirect_stdout(io.StringIO()),
                contextlib.redirect_stderr(io.StringIO()) as stderr,
            ):
                status = pr_ai_detection.main(["--event", str(event), "--repo", "o/r", "--endpoint", ""])

        self.assertEqual(0, status)
        self.assertEqual([], client.added)
        model.assert_not_called()
        self.assertIn("GitHub Models was retired", stderr.getvalue())

    def test_retired_endpoint_does_not_fail_the_run(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            event = write_event(tmp, {"pull_request": {"number": 7, "title": "feat: thing", "body": "Body"}})
            with (
                mock.patch.object(pr_ai_detection, "ChatCompletions") as model,
                contextlib.redirect_stderr(io.StringIO()) as stderr,
            ):
                status = pr_ai_detection.main(
                    [
                        "--event",
                        str(event),
                        "--repo",
                        "o/r",
                        "--endpoint",
                        pr_ai_detection.RETIRED_MODELS_ENDPOINT,
                    ]
                )

        self.assertEqual(0, status)
        model.assert_not_called()
        self.assertIn("GitHub Models was retired", stderr.getvalue())

    def test_classifier_failure_does_not_fail_the_run(self) -> None:
        client = FakeLabelClient()
        with tempfile.TemporaryDirectory() as tmp:
            event = write_event(tmp, {"pull_request": {"number": 7, "title": "feat: thing", "body": "Body"}})
            with (
                mock.patch.object(pr_ai_detection, "GitHub", return_value=client),
                mock.patch.object(pr_ai_detection, "ChatCompletions", return_value=FailingModel()),
                contextlib.redirect_stdout(io.StringIO()),
                contextlib.redirect_stderr(io.StringIO()) as stderr,
            ):
                status = pr_ai_detection.main(
                    ["--event", str(event), "--repo", "o/r", "--endpoint", "https://example.invalid/chat"]
                )

        self.assertEqual(0, status)
        self.assertEqual([], client.added)
        self.assertIn("skipping AI-generated detection for #7", stderr.getvalue())

    def test_configured_endpoint_can_label_an_issue_comment(self) -> None:
        client = FakeLabelClient()
        model = FakeModel(True)
        with tempfile.TemporaryDirectory() as tmp:
            event = write_event(
                tmp,
                {"issue": {"number": 9, "title": "Crash", "body": "Steps"}, "comment": {"body": "generated text"}},
            )
            with (
                mock.patch.object(pr_ai_detection, "GitHub", return_value=client),
                mock.patch.object(pr_ai_detection, "ChatCompletions", return_value=model),
                contextlib.redirect_stdout(io.StringIO()),
            ):
                status = pr_ai_detection.main(
                    ["--event", str(event), "--repo", "o/r", "--endpoint", "https://example.invalid/chat"]
                )

        self.assertEqual(0, status)
        self.assertEqual([(9, LABEL)], client.added)
        self.assertEqual(["generated text"], model.seen)


class SyncTests(unittest.TestCase):
    def test_ai_detection_adds_the_label(self) -> None:
        client = FakeLabelClient()
        model = FakeModel(True)
        added = quiet_sync(client, model, 12, "feat: thing", "Body")
        self.assertTrue(added)
        self.assertEqual([(12, LABEL)], client.added)
        self.assertEqual(["feat: thing\n\nBody"], model.seen)

    def test_human_content_is_left_alone(self) -> None:
        client = FakeLabelClient()
        added = quiet_sync(client, FakeModel(False), 12, "fix: thing", "Body")
        self.assertFalse(added)
        self.assertEqual([], client.added)

    def test_existing_label_is_not_reapplied(self) -> None:
        client = FakeLabelClient({LABEL})
        model = FakeModel(True)
        added = quiet_sync(client, model, 12, "feat: thing", "Body")
        self.assertFalse(added)
        self.assertEqual([], client.added)
        self.assertEqual([], model.seen)

    def test_empty_text_is_not_classified(self) -> None:
        client = FakeLabelClient()
        model = FakeModel(True)
        added = quiet_sync(client, model, 12, "", "   ")
        self.assertFalse(added)
        self.assertEqual([], client.added)
        self.assertEqual([], model.seen)


if __name__ == "__main__":
    unittest.main()
