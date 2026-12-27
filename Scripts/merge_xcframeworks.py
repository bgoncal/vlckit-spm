#!/usr/bin/env python3
"""Join several xcframeworks into one, and describe what is inside it.

    merge_xcframeworks.py merge OUT.xcframework IN.xcframework [IN.xcframework ...]
    merge_xcframeworks.py manifest ANY.xcframework

`xcodebuild -create-xcframework` refuses frameworks with different names, and VLCKit has one
name per platform (MobileVLCKit, TVVLCKit, VLCKit). An xcframework is only a folder per slice
plus an Info.plist listing them, so the merge copies each slice folder untouched and writes
the joined list.

`manifest` prints one line per framework binary: slice, architectures, size, SHA-256. Two
xcframeworks with the same manifest hold the same binaries.
"""

import hashlib
import plistlib
import shutil
import subprocess
import sys
from pathlib import Path


def libraries(xcframework: Path) -> list[dict]:
    with open(xcframework / "Info.plist", "rb") as handle:
        return plistlib.load(handle)["AvailableLibraries"]


def binary_path(xcframework: Path, library: dict) -> Path:
    framework = xcframework / library["LibraryIdentifier"] / library["LibraryPath"]
    name = Path(library["LibraryPath"]).stem
    # A macOS framework keeps its binary behind the Versions/Current symlink.
    return (framework / name).resolve()


def merge(output: Path, inputs: list[Path]) -> None:
    if output.exists():
        sys.exit(f"{output} already exists; remove it first.")
    merged: list[dict] = []
    seen: set[str] = set()
    output.mkdir(parents=True)
    for xcframework in inputs:
        for library in libraries(xcframework):
            identifier = library["LibraryIdentifier"]
            if identifier in seen:
                sys.exit(f"Slice {identifier} appears twice (second time in {xcframework}).")
            seen.add(identifier)
            # symlinks=True keeps the macOS framework's Versions/ layout intact.
            shutil.copytree(xcframework / identifier, output / identifier, symlinks=True)
            merged.append(library)
    merged.sort(key=lambda library: library["LibraryIdentifier"])
    with open(output / "Info.plist", "wb") as handle:
        plistlib.dump(
            {
                "AvailableLibraries": merged,
                "CFBundlePackageType": "XFWK",
                "XCFrameworkFormatVersion": "1.0",
            },
            handle,
        )


def manifest(xcframework: Path) -> None:
    for library in sorted(libraries(xcframework), key=lambda item: item["LibraryIdentifier"]):
        binary = binary_path(xcframework, library)
        archs = subprocess.run(
            ["lipo", "-archs", str(binary)], capture_output=True, text=True, check=True
        ).stdout.split()
        digest = hashlib.sha256()
        with open(binary, "rb") as handle:
            for chunk in iter(lambda: handle.read(1 << 20), b""):
                digest.update(chunk)
        print(
            f"{library['LibraryIdentifier']}  {Path(library['LibraryPath']).stem}  "
            f"{'+'.join(sorted(archs))}  {binary.stat().st_size}  {digest.hexdigest()}"
        )


def main() -> None:
    if len(sys.argv) >= 4 and sys.argv[1] == "merge":
        merge(Path(sys.argv[2]), [Path(item) for item in sys.argv[3:]])
    elif len(sys.argv) == 3 and sys.argv[1] == "manifest":
        manifest(Path(sys.argv[2]))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
