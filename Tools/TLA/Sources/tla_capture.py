"""Record an explicitly selected Git model using the trusted installation's checker."""

from __future__ import annotations

import hashlib
import json
import os
import re
import stat
import subprocess
import sys
import uuid
from zipfile import ZipFile
from pathlib import Path

from Tools.TLA.Manifest.Sources.tla_manifest import TlaCheckError, load_manifest
from Tools.TLA.Manifest.Sources.tla_selection import TLA_ROOTS, model_root
from Tools.TLA.Sources import tla_check, tla_trace

SAFE_NAME = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}")
MAX_BYTES = 2 * 1024 * 1024
MAX_RECEIPT = 224 * 1024


def sha(data):
    return hashlib.sha256(data).hexdigest()


def review_folder(repository, revision, spec):
    # Explicit paths in other repositories need no Where convention.
    if "/" in spec and not spec.startswith(TLA_ROOTS):
        return spec
    prefix = model_root(repository, revision)
    if "/" not in spec:
        return prefix + spec
    if not spec.startswith(prefix):
        raise ValueError("The specification folder does not match the pinned revision.")
    return spec


def capture_inputs(repository, revision, folder, target):
    if (
        not re.fullmatch("[0-9a-f]{40}", revision)
        or len(folder.encode()) > 512
        or not all(SAFE_NAME.fullmatch(part) for part in folder.split("/"))
    ):
        raise ValueError("Choose a full Git commit and a specification folder name.")

    def git(*args):
        return subprocess.check_output(
            ["git", "--no-replace-objects", "-C", str(repository), *args]
        )

    if (
        git("rev-parse", "--verify", revision + "^{commit}").decode().strip()
        != revision
    ):
        raise ValueError("The requested object must be a commit.")
    prefix = Path()
    for component in folder.split("/"):
        prefix /= component
        directory = git("ls-tree", "-z", revision, "--", prefix.as_posix())
        if not directory.startswith(b"040000 tree "):
            raise ValueError(f"Missing or unsafe model directory {prefix}")
    raw = git("ls-tree", "-z", "-l", revision + ":" + folder)
    result = {}
    size = 0
    target.mkdir()
    for record in raw.split(b"\0"):
        if not record:
            continue
        fields, name = record.split(b"\t", 1)
        mode, kind, oid, length = fields.split()
        if mode != b"100644" or kind != b"blob":
            raise ValueError("Recording requires regular, non-executable model inputs.")
        if name.lower().endswith((b".md", b".markdown")) or name == b".ciconfig":
            continue
        name = name.decode("utf-8")
        if not SAFE_NAME.fullmatch(name) or not (
            name == "manifest.json" or name.endswith((".tla", ".cfg"))
        ):
            raise ValueError(
                "Recording supports flat folders of regular model files, configs, a manifest and Markdown."
            )
        size += int(length)
        if size > MAX_BYTES or len(result) >= 128:
            raise ValueError("The model exceeds the recording limits.")
        data = git("cat-file", "blob", oid.decode("ascii"))
        (target / name).write_bytes(data)
        result[name] = sha(data)
    if "manifest.json" not in result:
        raise ValueError("The selected folder has no manifest.json.")
    return result


def checked_manifest(snapshot):
    manifest = snapshot / "manifest.json"
    definition = json.loads(manifest.read_text())
    if (
        not isinstance(definition, dict)
        or not isinstance(definition.get("cases"), list)
        or not all(isinstance(case, dict) for case in definition["cases"])
    ):
        raise ValueError("The manifest requires a list of cases.")
    names = [
        definition.get("module", ""),
        *(c.get("name", "") for c in definition["cases"]),
        *(c.get("config", "") for c in definition["cases"]),
    ]
    if (
        not all(isinstance(n, str) and SAFE_NAME.fullmatch(n) for n in names)
        or len(names) > 129
    ):
        raise ValueError("The manifest contains unsupported names or too many cases.")
    # Historical raw TLA+ manifests predate the source field. Ambiguous
    # algorithms require an explicit source declaration.
    module = (snapshot / definition["module"]).read_text()
    if "source" not in definition:
        if "--algorithm" in module or "--fair algorithm" in module:
            raise ValueError("This algorithm needs an explicit source declaration.")
        definition["source"] = "tla"
        manifest.write_text(json.dumps(definition))
    return load_manifest(manifest)


def witness_run(case, condition, module, directory, jar, java, states_dir, runner):
    # Restrict the optional predicate to a conjunction of existing identifiers.
    # The operator adds an observation to the imported specification.
    if (
        not re.fullmatch(
            tla_trace.IDENT + r"(?:\s*/\\\s*" + tla_trace.IDENT + ")*", condition
        )
        or len(condition) > 512
    ):
        raise ValueError("The witness condition must name predicates joined by /\\.")
    wrapper = "MrReviewReachability"
    config = directory / (wrapper + ".cfg")
    wrapper_module = directory / (wrapper + ".tla")
    with wrapper_module.open("x") as stream:
        stream.write(
            f"---- MODULE {wrapper} ----\nEXTENDS {Path(module).stem}\nMrReviewWitnessMissing == ~({condition})\n====\n"
        )
    with config.open("x") as stream:
        stream.write(
            (directory / case.config).read_text()
            + "\nINVARIANT MrReviewWitnessMissing\n"
        )
    cmd = tla_check.tlc_command(java, jar, wrapper_module.name, config.name, states_dir)
    run = runner(cmd, cwd=directory, capture_output=True, text=True, check=False)
    return run.returncode, run.stdout + run.stderr


def trace_excerpt(log, state):
    lines = log.splitlines()
    for i, text in enumerate(lines):
        found = tla_trace.STATE.fullmatch(text)
        if found and int(found[1]) >= state:
            # Expose only the trace section. Diagnostic lines include private paths.
            excerpt = [text]
            for value in lines[i + 1 : i + 7]:
                if not (value.startswith("/\\ ") or value.startswith(" ")):
                    break
                excerpt.append(value)
            return "\n".join(
                "".join(c if c.isprintable() else " " for c in x)[:220] for x in excerpt
            )
    return None


def case_output(case, log, code, model, source, generated, raw, witness=None):
    prop = re.search(
        r"^Error: Invariant (" + tla_trace.IDENT + r") is violated\.$", log, re.M
    )
    property_name = prop[1] if prop else None
    if code == 0 and tla_check.CLEAN_CHECK_MESSAGE in log:
        outcome = "boundedPass"
    elif code == 12 and property_name == "MrReviewWitnessMissing" and witness:
        outcome = "witness"
    elif code in (11, 12, 13) and (prop or "Temporal properties were violated" in log):
        outcome = "violation"
    else:
        outcome = "inconclusive"
    steps, detail = [], None
    if outcome in ("witness", "violation"):
        marker = re.search(
            r"^Error: (?:The behavior up to this point is|The following behavior constitutes a counter-example):\s*$",
            log,
            re.M,
        )
        if marker:
            steps, detail = tla_trace.states(
                log[marker.end() :], model, source, generated, raw
            )
        else:
            detail = "TLC reported the result without a state sequence."
    stats = tla_check.parse_stats(log, 0)
    if witness:
        matches = outcome == "witness"
    elif case.expectation == "pass":
        matches = outcome == "boundedPass"
    else:
        matches = bool(
            outcome == "violation"
            and case.output_contains
            and case.output_contains in log
        )
    return dict(
        name=case.name if not witness else case.name + "-witness",
        config=case.config,
        outcome=outcome,
        property=property_name if outcome != "witness" else witness,
        steps=steps,
        generated=stats.get("generatedStates"),
        distinct=stats.get("distinctStates"),
        depth=stats.get("depth"),
        logSHA256=sha(log.encode()),
        detail=detail,
        excerpt=trace_excerpt(log, len(steps) + 1) if detail else None,
        expected=case.expectation if not witness else "witness",
        matchedExpectation=matches,
    )


def publish(evidence, folder):
    def encode():
        return json.dumps(
            evidence, ensure_ascii=False, separators=(",", ":"), sort_keys=True
        ).encode()

    data = encode()
    while len(data) > MAX_RECEIPT:
        # Keep result summaries even when a full trace is too large for the
        # bounded import. Every retained timeline is a contiguous prefix.
        cases = [case for case in evidence["cases"] if case["steps"]]
        if not cases:
            raise ValueError("The capture summaries exceed the private import limit.")
        case = max(cases, key=lambda item: len(json.dumps(item["steps"])))
        del case["steps"][len(case["steps"]) // 2 :]
        case["detail"] = (
            "Playback stops at the import size limit. The raw run retains the complete log."
        )
        data = encode()
    folder.mkdir(exist_ok=True, parents=True, mode=0o700)
    info = folder.lstat()
    if (
        not stat.S_ISDIR(info.st_mode)
        or info.st_uid != os.getuid()
        or info.st_mode & 0o077
    ):
        raise ValueError(
            "The evidence directory must be private and owned by this account."
        )
    rid = str(uuid.uuid4())
    with os.fdopen(
        os.open(folder / (rid + ".json"), os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600),
        "wb",
    ) as file:
        file.write(data)
    print("Recorded Mr Review run " + rid)
    return rid


def capture(repository, run, jar, revision, spec, witness, condition):
    snapshot = run / "snapshot"
    spec = review_folder(repository, revision, spec)
    inputs = capture_inputs(repository, revision, spec, snapshot)
    manifest = checked_manifest(snapshot)
    case_by_name = {case.name: case for case in manifest.cases}
    if witness and (
        witness not in case_by_name
        or case_by_name[witness].expectation != "pass"
        or witness + "-witness" in case_by_name
    ):
        raise ValueError("Select a passing manifest case for the witness.")
    java = tla_check.java_command_prefix(os.environ)
    java_build = subprocess.check_output(
        [*java, "-version"], stderr=subprocess.STDOUT, text=True
    ).splitlines()[0]
    if sha(jar.read_bytes()) != tla_check.TLC_SHA256:
        raise ValueError("The TLC artifact does not match the pinned build.")
    versions = tla_check.ToolVersions(
        tla_check.TLC_VERSION,
        tla_check.PLUSCAL_VERSION,
        tla_check.JAVA_VERSION,
        tla_check.TLC_SHA256,
    )
    env = dict(os.environ)
    # Explicit checkout, observer and tool identity are fixed before any case runs.
    run_error = None
    codes = []
    private_tmp = run / "java-tmp"
    private_tmp.mkdir(mode=0o700)
    for inherited in (
        "TLA_LIBRARY",
        "CLASSPATH",
        "JAVA_TOOL_OPTIONS",
        "JDK_JAVA_OPTIONS",
        "_JAVA_OPTIONS",
    ):
        env.pop(inherited, None)
    with ZipFile(jar) as archive:
        standard = {
            Path(member).name
            for member in archive.namelist()
            if member.startswith("tla2sany/StandardModules/")
            and member.endswith(".tla")
        }

    def record_process(command, **kwargs):
        arguments = [
            *command[: len(java)],
            "-Djava.io.tmpdir=" + str(private_tmp),
            *command[len(java) :],
        ]
        done = subprocess.run(arguments, env=env, **kwargs)
        if "-config" in command:
            codes.append(done.returncode)
            for module_path in re.findall(r"^Parsing file (.+)$", done.stdout, re.M):
                parsed = Path(module_path).resolve()
                if parsed.parent == Path(kwargs["cwd"]).resolve():
                    continue
                if parsed.parent == private_tmp.resolve() and parsed.name in standard:
                    continue
                raise ValueError(
                    "TLC loaded a module outside the captured inputs and pinned standard library."
                )
        return done

    try:
        tla_check.run_manifest(
            snapshot / "manifest.json",
            snapshot,
            run / "check",
            jar,
            versions,
            environment=env,
            process_runner=record_process,
        )
    except TlaCheckError as error:
        run_error = error
    summary = json.loads((run / "check/summary.json").read_text())
    generated_dir = run / "check/generated"
    generated = (generated_dir / manifest.module).read_bytes()
    original = (snapshot / manifest.module).read_text().splitlines()
    translated = generated.decode().splitlines()
    model = Path(manifest.module).stem

    def decode(case, log, code, condition=None):
        return case_output(
            case,
            log,
            code,
            model,
            original,
            translated,
            manifest.source == "tla",
            condition,
        )

    cases = []
    for result, code in zip(summary["cases"], codes):
        case = case_by_name[result["name"]]
        log = (run / "check" / result["log"]).read_text()
        cases.append(decode(case, log, code))
    if witness and not run_error:
        case = case_by_name[witness]
        code, log = witness_run(
            case,
            condition,
            manifest.module,
            generated_dir,
            jar,
            java,
            run / "check/states/MrReviewWitness",
            record_process,
        )
        (run / "witness.log").write_text(log)
        observation = decode(case, log, code, condition)
        observation["observerInputs"] = {
            name: sha((generated_dir / name).read_bytes())
            for name in ("MrReviewReachability.cfg", "MrReviewReachability.tla")
        }
        cases.append(observation)
        if (
            observation["outcome"] != "witness"
            or not observation["steps"]
            or observation["detail"]
        ):
            run_error = ValueError(
                "TLC did not record a complete witness for the requested condition."
            )
    evidence = dict(
        version=1,
        revision=revision,
        folder=spec,
        module=manifest.module,
        inputs=inputs,
        tools={**summary["tools"], "java": java_build},
        generatedSHA256=sha(generated),
        cases=cases,
        complete=run_error is None,
    )
    publish(evidence, Path.home() / "Library/Application Support/Mr Review Evidence")
    if run_error:
        raise run_error


if __name__ == "__main__":
    try:
        repo, run, jar, revision, spec, witness, condition = sys.argv[1:]
        capture(Path(repo), Path(run), Path(jar), revision, spec, witness, condition)
    except (
        OSError,
        ValueError,
        KeyError,
        subprocess.CalledProcessError,
        TlaCheckError,
    ) as error:
        print(error, file=sys.stderr)
        sys.exit(1)
