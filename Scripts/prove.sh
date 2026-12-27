#!/bin/bash
# Proves the xcframework in $VLCKIT_WORK/out before it is released.
#
#     Scripts/prove.sh [link] [play]            (default: both)
#
#   link   builds a package that takes the xcframework by path and uses VLC's classes, for
#          tvOS, iOS and macOS, device and simulator. A framework that is missing a slice, a
#          header or a linked library fails here.
#   play   runs Proving/Tests on an Apple TV simulator: a tone through the AudioUnit output
#          and through the sample-buffer output, with VLC's own log read for what went wrong.
#          It cannot hear; a change to the sound on a wireless speaker is proved on the device.
#
# Environment:
#   VLCKIT_WORK          where out/ is (default: .work in the repository).
#   VLCKIT_DERIVED_DATA  Xcode's build folder (default: $VLCKIT_WORK/DerivedData).
#   VLCKIT_TV_SIMULATOR  name of the Apple TV simulator to play on (default: VLCKit-AppleTV4K,
#                        created if missing). It is shut down afterwards, never deleted.

. "$(dirname "$0")/common.sh"

steps=("$@")
[ ${#steps[@]} -gt 0 ] || steps=(link play)

[ -d "$WORK/out/$ARTIFACT" ] || die "nothing to prove: $WORK/out/$ARTIFACT is missing"
derived=${VLCKIT_DERIVED_DATA:-$WORK/DerivedData}
proving=$WORK/proving

say "Setting up the proving package in $proving"
rm -rf "$proving"
mkdir -p "$proving"
cp -R "$REPO/Proving/Sources" "$REPO/Proving/Tests" "$proving/"
cp -R "$REPO/Sources/VLCKitSPM" "$proving/Sources/"
# A clone on the same volume: no bytes are copied.
cp -Rc "$WORK/out/$ARTIFACT" "$proving/$ARTIFACT"

# The package under proof is the real Package.swift with the binary taken by path, so the
# linker settings proved are the ones released.
python3 - "$REPO/Package.swift" "$proving/Package.swift" <<'PY'
import sys
from pathlib import Path
text = Path(sys.argv[1]).read_text()

def swap(old, new):
    global text
    if text.count(old) != 1:
        sys.exit(f"Package.swift no longer has: {old}")
    text = text.replace(old, new)

swap('.binaryTarget(name: "VLCKit-all", url: binaryURL, checksum: binaryChecksum),',
     '.binaryTarget(name: "VLCKit-all", path: "VLCKit-all.xcframework"),\n'
     '        .target(name: "Proving", dependencies: ["VLCKitSPM"]),\n'
     '        .testTarget(name: "ProvingTests", dependencies: ["Proving"],\n'
     '                    resources: [.copy("Resources/tone.mp4")]),')
swap('.library(name: "VLCKitSPM", targets: ["VLCKitSPM"]),',
     '.library(name: "Proving", targets: ["Proving"]),')
swap('name: "vlckit-spm",', 'name: "Proving",')
swap('platforms: [.iOS(.v12), .tvOS(.v12), .macOS(.v10_13)],',
     'platforms: [.iOS(.v15), .tvOS(.v15), .macOS(.v11)],')
Path(sys.argv[2]).write_text(text)
PY

xcb() {
    (cd "$proving" && xcodebuild "$@" \
        -derivedDataPath "$derived" -clonedSourcePackagesDirPath "$derived/SourcePackages")
}

for step in "${steps[@]}"; do
    case $step in
        link)
            for destination in "generic/platform=tvOS" "generic/platform=tvOS Simulator" \
                               "generic/platform=iOS" "generic/platform=iOS Simulator" \
                               "generic/platform=macOS"; do
                say "Linking for $destination"
                xcb build -scheme Proving -destination "$destination" > "$WORK/prove-link.log" 2>&1 \
                    || { grep -E "error" "$WORK/prove-link.log" | head -20; die "does not build for $destination (log: $WORK/prove-link.log)"; }
            done
            ;;
        play)
            command -v ffmpeg >/dev/null || die "ffmpeg is needed to make the test tone: brew install ffmpeg"
            mkdir -p "$proving/Tests/ProvingTests/Resources"
            ffmpeg -loglevel error -y -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=120" \
                -ac 2 -c:a aac -b:a 128k "$proving/Tests/ProvingTests/Resources/tone.mp4"

            name=${VLCKIT_TV_SIMULATOR:-VLCKit-AppleTV4K}
            udid=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
name = sys.argv[1]
for devices in json.load(sys.stdin)["devices"].values():
    for device in devices:
        if device["name"] == name:
            print(device["udid"]); sys.exit()
' "$name")
            if [ -z "$udid" ]; then
                say "Creating the simulator $name"
                udid=$(xcrun simctl create "$name" com.apple.CoreSimulator.SimDeviceType.Apple-TV-4K-3rd-generation-4K)
            fi
            say "Playing on $name ($udid)"
            status=0
            xcb test -scheme Proving -destination "platform=tvOS Simulator,id=$udid" \
                -collect-test-diagnostics never > "$WORK/prove-play.log" 2>&1 || status=$?
            xcrun simctl shutdown "$udid" 2>/dev/null || true
            grep -E "PROVING|Test Case .* (passed|failed)|error:|Executed [0-9]+ tests" "$WORK/prove-play.log" || true
            # A test filter that matches nothing also "succeeds": count what ran.
            ran=$(grep -c "Test Case .* passed" "$WORK/prove-play.log" || true)
            [ "$status" -eq 0 ] && [ "$ran" -ge 2 ] \
                || die "playback is not proved: xcodebuild exit $status, $ran test(s) passed (log: $WORK/prove-play.log)"
            ;;
        *) die "unknown step '$step' (link, play)" ;;
    esac
done

say "Proved: ${steps[*]}"
