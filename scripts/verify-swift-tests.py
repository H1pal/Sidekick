#!/usr/bin/env python3
"""Fail closed unless Swift Testing completed the independently discovered IDs."""
import collections
import json
from pathlib import Path
import sys


class IncompleteRun(ValueError):
    pass


def records(path):
    for number, line in enumerate(Path(path).read_text(encoding="utf-8").splitlines(), 1):
        if not line.lstrip().startswith("{"):
            continue  # SwiftPM and the tests may also write human-readable output.
        try:
            record = json.loads(line)
        except json.JSONDecodeError as error:
            raise IncompleteRun(f"Malformed JSON at {path}:{number}") from error
        if record.get("kind") not in {"test", "event"}:
            continue  # The JSON ABI permits future record kinds.
        if record.get("version") != 0 or not isinstance(record.get("payload"), dict):
            raise IncompleteRun(f"Unsupported Swift Testing record at {path}:{number}")
        yield record


def verify(discovery_path, events_path):
    discovered = {}
    known_ids = set()
    for record in records(discovery_path):
        payload = record["payload"]
        if record["kind"] != "test":
            continue
        identifier = payload.get("id")
        if not isinstance(identifier, str) or not identifier:
            raise IncompleteRun("Discovery contains an invalid test ID")
        known_ids.add(identifier)
        if payload.get("kind") == "function":
            if identifier in discovered:
                raise IncompleteRun(f"Duplicate discovered function: {identifier}")
            discovered[identifier] = payload
    if not discovered:
        raise IncompleteRun("Discovery produced no Swift Testing functions")

    starts, ends = collections.Counter(), collections.Counter()
    case_starts, case_ends = collections.Counter(), collections.Counter()
    active_ids = set()
    active_run = False
    run_starts = run_ends = 0
    for record in records(events_path):
        if record["kind"] == "test":
            # Swift 6.1 list emits functions only; its runtime also declares suites.
            # Accept only explicit suite metadata, never an unknown function ID.
            payload = record["payload"]
            if payload.get("kind") == "suite":
                identifier = payload.get("id")
                if not isinstance(identifier, str) or not identifier or identifier in discovered:
                    raise IncompleteRun("Runtime contains an invalid suite ID")
                known_ids.add(identifier)
            continue
        event = record["payload"]
        kind, identifier = event.get("kind"), event.get("testID")
        if kind == "runStarted":
            if active_run:
                raise IncompleteRun("A test process started before the prior run ended")
            active_run = True
            run_starts += 1
        elif kind == "runEnded":
            if not active_run or active_ids:
                raise IncompleteRun(f"Run ended with unfinished tests: {sorted(active_ids)}")
            active_run = False
            run_ends += 1
        elif kind in {"testStarted", "testEnded", "testCaseStarted", "testCaseEnded"}:
            if not active_run or identifier not in known_ids:
                raise IncompleteRun(f"Event outside its discovered test run: {identifier}")
            if kind == "testStarted":
                if identifier in active_ids:
                    raise IncompleteRun(f"Test started twice: {identifier}")
                active_ids.add(identifier)
                starts[identifier] += 1
            elif kind == "testEnded":
                if identifier not in active_ids or case_starts[identifier] != case_ends[identifier]:
                    raise IncompleteRun(f"Test ended before its cases completed: {identifier}")
                active_ids.remove(identifier)
                ends[identifier] += 1
            else:
                if identifier not in active_ids:
                    raise IncompleteRun(f"Case event outside its active test: {identifier}")
                if kind == "testCaseStarted":
                    case_starts[identifier] += 1
                else:
                    case_ends[identifier] += 1
                    if case_ends[identifier] > case_starts[identifier]:
                        raise IncompleteRun(f"Case ended without starting: {identifier}")
        elif kind in {"testSkipped", "testCancelled", "testCaseCancelled"}:
            raise IncompleteRun(f"Skipped or cancelled test: {identifier}")
        elif kind == "issueRecorded" and event.get("issue", {}).get("isFailure", True):
            raise IncompleteRun(f"Swift Testing recorded a failure: {identifier}")
    if not run_starts or active_run or run_starts != run_ends:
        raise IncompleteRun(f"Incomplete run lifecycle: {run_ends}/{run_starts} runEnded events")
    for identifier, payload in discovered.items():
        if starts[identifier] != 1 or ends[identifier] != 1:
            raise IncompleteRun(f"Discovered test did not complete exactly once: {identifier}")
        if payload.get("isParameterized") and not case_starts[identifier]:
            raise IncompleteRun(f"Parameterized test ran no cases: {identifier}")
    modules = collections.Counter(identifier.split(".", 1)[0] for identifier in discovered)
    return {"schema_version": 0, "discovered": len(discovered), "completed": len(discovered),
            "complete_runs": run_ends, "completed_cases": sum(case_ends.values()),
            "modules": dict(sorted(modules.items())), "function_ids": sorted(discovered)}


def main():
    if len(sys.argv) != 4:
        raise SystemExit("usage: verify-swift-tests.py DISCOVERY_LOG RUN_LOG RESULT_JSON")
    try:
        result = verify(sys.argv[1], sys.argv[2])
    except (OSError, ValueError, TypeError, KeyError) as error:
        raise SystemExit(f"Swift test completion FAILED: {error}") from error
    Path(sys.argv[3]).write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(f"Swift test completion verified: {result['completed']}/{result['discovered']} functions; "
          f"{result['complete_runs']} complete runs; {result['completed_cases']} completed cases")
    print("SWIFT_TEST_COMPLETION_JSON=" + json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    main()
