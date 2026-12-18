"""Measure real Mac Catalyst file navigation without opening a paired reader."""

import argparse
import platform
import plistlib
import shutil
import subprocess
import tempfile
from pathlib import Path

from Tools.repository import repository_root

HERE = Path(__file__).resolve().parent
ROOT = repository_root(__file__)


def build(work: Path) -> Path:
    derived = work / "DerivedData"
    subprocess.run(
        [
            "xcodebuild",
            "-workspace",
            "StuffApps.xcworkspace",
            "-scheme",
            "MrReview",
            "-configuration",
            "Debug",
            "-destination",
            "platform=macOS,variant=Mac Catalyst,arch=arm64",
            "-derivedDataPath",
            str(derived),
            "CODE_SIGNING_ALLOWED=NO",
            "SWIFT_OPTIMIZATION_LEVEL=-O",
            "GCC_OPTIMIZATION_LEVEL=s",
            "build",
        ],
        cwd=ROOT,
        check=True,
    )
    return derived / "Build/Products/Debug-maccatalyst"


def probe(work: Path, products: Path) -> Path:
    app = work / "NavigationProbe.app"
    contents = app / "Contents"
    binary = contents / "MacOS/NavigationProbe"
    binary.parent.mkdir(parents=True)
    resources = contents / "Resources"
    resources.mkdir()
    for bundle in products.glob("*.bundle"):
        shutil.copytree(bundle, resources / bundle.name)

    # Inherit the deployment target and Catalyst scene metadata. The probe
    # never registers Mr Review's deep links or opens its app or Keychain group.
    info = plistlib.loads((products / "MrReview.app/Contents/Info.plist").read_bytes())
    info.pop("CFBundleURLTypes", None)
    info.update(
        CFBundleIdentifier="com.stuff.mrreview.navigation-probe",
        CFBundleExecutable="NavigationProbe",
        CFBundleDisplayName="Navigation probe",
        CFBundleName="NavigationProbe",
    )
    (contents / "Info.plist").write_bytes(plistlib.dumps(info))
    sdk = Path(
        subprocess.check_output(
            ["xcrun", "--sdk", "macosx", "--show-sdk-path"], text=True
        ).strip()
    )
    support = sdk / "System/iOSSupport"
    subprocess.run(
        [
            "xcrun",
            "swiftc",
            "-swift-version",
            "6",
            "-parse-as-library",
            "-sdk",
            str(sdk),
            "-target",
            f"arm64-apple-ios{info['LSMinimumSystemVersion']}-macabi",
            "-F",
            str(support / "System/Library/Frameworks"),
            "-I",
            str(support / "usr/include"),
            "-L",
            str(support / "usr/lib"),
            "-F",
            str(products),
            "-module-cache-path",
            str(work / "ModuleCache"),
            str(HERE / "NavigationProbe.swift"),
            str(ROOT / "Apple/Apps/MrReview/MrReviewUI/Tests/CachedPullReview.swift"),
            "-o",
            str(binary),
        ],
        check=True,
    )
    subprocess.run(["codesign", "-s", "-", "--force", str(app)], check=True)
    return binary


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--products",
        type=Path,
        help="reuse an existing Debug-maccatalyst products directory",
    )
    parser.add_argument("--files", type=int, default=750)
    parser.add_argument("--lines", type=int, help="default 300, or 48 with --routes")
    parser.add_argument(
        "--routes",
        action="store_true",
        help="check continuous scrolling, exact line links and return navigation",
    )
    args = parser.parse_args()
    if platform.system() != "Darwin" or platform.machine() != "arm64":
        parser.error("Run on an Apple silicon Mac in a logged-in GUI session.")
    if args.lines is None:
        args.lines = 48 if args.routes else 300
    if args.routes and args.lines < 24:
        parser.error("Use at least 24 lines per file with --routes.")
    if args.files < 64 or args.lines < 1:
        parser.error("Use at least 64 files and one line per file.")
    with tempfile.TemporaryDirectory(prefix="mr-review-navigation-") as temporary:
        work = Path(temporary)
        binary = probe(work, args.products.resolve() if args.products else build(work))
        try:
            # Catalyst can exit before opening a scene. Require the measured
            # result as well as a successful exit from the temporary app.
            arguments = [str(binary), str(args.files), str(args.lines)]
            if args.routes:
                arguments.append("--routes")
            result = subprocess.run(
                arguments,
                timeout=120,
                stdout=subprocess.PIPE,
                text=True,
                check=False,
            )
        except subprocess.TimeoutExpired as error:
            if error.stdout:
                print(error.stdout.decode(errors="replace"))
            raise SystemExit(
                "FAIL. Catalyst did not finish within two minutes."
            ) from None
        print(result.stdout, end="")
        if result.returncode:
            raise SystemExit(
                f"Navigation probe exited with status {result.returncode}."
            )
        if not any(line.startswith("PASS.") for line in result.stdout.splitlines()):
            raise SystemExit("FAIL. Catalyst exited without completing the review.")


if __name__ == "__main__":
    main()
