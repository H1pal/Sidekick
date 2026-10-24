"""Exercise check.sh against Swift's observable discovery/event protocol."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
A = "CoreTests.Spec/first()/Spec.swift:4:2"
B = "UITests.Spec/second()/Spec.swift:8:2"


def test_record(identifier):
    return {"version": 0, "kind": "test", "payload": {
        "id": identifier, "kind": "function", "name": identifier.split("/")[1],
        "isParameterized": False}}


def event(kind, identifier=None, **fields):
    payload = {"kind": kind, **fields}
    if identifier is not None:
        payload["testID"] = identifier
    return {"version": 0, "kind": "event", "payload": payload}


def completed(*identifiers):
    records = [event("runStarted")]
    for identifier in identifiers:
        records += [event("testStarted", identifier), event("testCaseStarted", identifier),
                    event("testCaseEnded", identifier), event("testEnded", identifier)]
    return records + [event("runEnded")]


class CompletionGateTests(unittest.TestCase):
    def invoke(self, records, discovery=None, exit_status=0, tail="", emit_stream=True):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            fixture = base / "fixture.json"
            fixture.write_text(json.dumps({"discovery": discovery if discovery is not None else
                                          [test_record(A), test_record(B)],
                                          "run": records, "exit_status": exit_status, "tail": tail,
                                          "emit_stream": emit_stream}))
            binaries = base / "bin"
            binaries.mkdir()
            swift = binaries / "swift"
            swift.write_text('''#!/usr/bin/env python3
import json, os, pathlib, sys
fixture = json.loads(pathlib.Path(os.environ["SIDEKICK_TEST_FIXTURE"]).read_text())
args = sys.argv[1:]
if args and args[0] == "test":
    listing = "list" in args or "--list-tests" in args
    output = "".join(json.dumps(record) + "\\n" for record in fixture["discovery" if listing else "run"])
    if listing:
        print(output, end="", flush=True)
    elif fixture["emit_stream"]:
        path = args[args.index("--event-stream-output-path") + 1]
        pathlib.Path(path).write_text(output + fixture["tail"])
    sys.exit(0 if listing else fixture["exit_status"])
if args and args[0] == "build":
    pathlib.Path(os.environ["SIDEKICK_TEST_BUILT"]).write_text("built")
sys.exit(0)
''')
            swift.chmod(0o755)
            xcrun = binaries / "xcrun"
            xcrun.write_text("#!/bin/sh\nexit 0\n")
            xcrun.chmod(0o755)
            marker = base / "built"
            env = dict(os.environ, PATH=str(binaries) + os.pathsep + os.environ["PATH"],
                       SIDEKICK_TEST_FIXTURE=str(fixture), SIDEKICK_TEST_BUILT=str(marker),
                       SIDEKICK_BUILD_PATH=str(base / "scratch"))
            result = subprocess.run(["bash", str(ROOT / "scripts/check.sh")], env=env,
                                    text=True, capture_output=True)
            return result.returncode, marker.exists(), result.stdout + result.stderr

    def assert_rejected(self, records, **kwargs):
        status, built, output = self.invoke(records, **kwargs)
        self.assertNotEqual(status, 0, output)
        self.assertFalse(built, "The app build must wait for complete test evidence")

    def test_complete_aggregate_run_allows_the_app_build(self):
        status, built, output = self.invoke(completed(A, B))
        self.assertEqual(status, 0, output)
        self.assertTrue(built)

    def test_complete_multiple_processes_cover_the_same_discovery(self):
        status, built, output = self.invoke(completed(A) + completed(B))
        self.assertEqual(status, 0, output)
        self.assertTrue(built)

    def test_runtime_declared_suite_does_not_require_list_suite_metadata(self):
        suite = "UITests.Spec"
        metadata = {"version": 0, "kind": "test", "payload": {
            "id": suite, "kind": "suite", "name": "Spec"}}
        records = completed(A, B)
        records.insert(1, event("testStarted", suite))
        records.insert(-1, event("testEnded", suite))
        status, built, output = self.invoke([metadata] + records)
        self.assertEqual(status, 0, output)
        self.assertTrue(built)

    def test_runtime_function_metadata_cannot_admit_an_unknown_function(self):
        unknown = "OtherTests/replacement()"
        self.assert_rejected([test_record(unknown)] + completed(A, unknown))

    def test_parameterized_function_must_complete_at_least_one_case(self):
        metadata = [test_record(A), test_record(B)]
        metadata[1]["payload"]["isParameterized"] = True
        records = completed(A, B)
        records.remove(event("testCaseStarted", B))
        records.remove(event("testCaseEnded", B))
        self.assert_rejected(records, discovery=metadata)

    def test_exit_zero_with_an_unfinished_test_fails_closed(self):
        self.assert_rejected(completed(A)[:-1] + [event("testStarted", B)])

    def test_missing_run_ended_fails_even_when_all_test_ended(self):
        self.assert_rejected(completed(A, B)[:-1])

    def test_undispatched_discovered_test_is_not_silently_lost(self):
        self.assert_rejected(completed(A))

    def test_unknown_test_id_cannot_replace_a_discovered_test(self):
        self.assert_rejected(completed(A, "OtherTests/replacement()"))

    def test_duplicate_completed_test_cannot_hide_a_missing_test(self):
        self.assert_rejected(completed(A, A))

    def test_empty_discovery_cannot_report_success(self):
        self.assert_rejected(completed(), discovery=[])

    def test_a_skipped_test_is_not_a_completed_test(self):
        self.assert_rejected(completed(A)[:-1] + [event("testSkipped", B), event("runEnded")])

    def test_recorded_failure_is_not_overridden_by_exit_zero(self):
        records = completed(A, B)
        records.insert(-1, event("issueRecorded", A, issue={"isFailure": True, "isKnown": False}))
        self.assert_rejected(records)

    def test_nonparameterized_functions_complete_without_case_events(self):
        records = completed(A, B)
        records.remove(event("testCaseStarted", B))
        records.remove(event("testCaseEnded", B))
        status, built, output = self.invoke(records)
        self.assertEqual(status, 0, output)
        self.assertTrue(built)

    def test_incomplete_parameter_case_is_rejected(self):
        records = completed(A, B)
        records.remove(event("testCaseEnded", B))
        self.assert_rejected(records)

    def test_truncated_json_at_process_exit_is_rejected(self):
        self.assert_rejected(completed(A, B), tail='{"version":0,"kind":"event"')

    def test_exit_zero_without_a_fresh_stream_fails_closed(self):
        self.assert_rejected(completed(A, B), emit_stream=False)

    def test_process_failure_stays_a_failure_with_complete_events(self):
        self.assert_rejected(completed(A, B), exit_status=7)


if __name__ == "__main__":
    unittest.main()
