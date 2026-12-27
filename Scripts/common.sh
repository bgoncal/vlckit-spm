# Shared by the scripts in this folder. Source it; do not run it.

set -euo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../upstream.env
. "$REPO/upstream.env"

# Everything large (downloads, sources, build output) goes here, never into the repository.
WORK=${VLCKIT_WORK:-$REPO/.work}
ARTIFACT=VLCKit-all.xcframework

say() { printf '\n== %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

# fetch_official <ios|tvos|macos>
# Downloads VideoLAN's archive for one platform, refuses it unless its SHA-256 is the pinned
# one, unpacks it, and prints the path of the xcframework inside.
fetch_official() {
    local platform=$1 url sha
    case $platform in
        ios)   url=$IOS_URL;   sha=$IOS_SHA256 ;;
        tvos)  url=$TVOS_URL;  sha=$TVOS_SHA256 ;;
        macos) url=$MACOS_URL; sha=$MACOS_SHA256 ;;
        *) die "unknown platform '$platform'" ;;
    esac

    local dir=$WORK/official/$platform archive
    archive=$dir/$(basename "$url")
    mkdir -p "$dir"
    if [ ! -f "$archive" ] || [ "$(shasum -a 256 "$archive" | cut -d' ' -f1)" != "$sha" ]; then
        curl -fL --retry 4 --retry-delay 5 -o "$archive" "$url" >&2
    fi
    local got
    got=$(shasum -a 256 "$archive" | cut -d' ' -f1)
    [ "$got" = "$sha" ] || die "$archive has SHA-256 $got, expected $sha"

    rm -rf "$dir/unpacked"
    mkdir -p "$dir/unpacked"
    tar -xf "$archive" -C "$dir/unpacked"
    local found
    found=$(find "$dir/unpacked" -maxdepth 2 -name '*.xcframework' -print -quit)
    [ -n "$found" ] || die "no xcframework inside $archive"
    printf '%s\n' "$found"
}

# assemble <xcframework>...
# Joins the given xcframeworks into $WORK/out/VLCKit-all.xcframework, zips it, and writes the
# zip's SwiftPM checksum and the manifest of its binaries beside it.
assemble() {
    local out=$WORK/out
    rm -rf "$out"
    mkdir -p "$out"
    python3 "$REPO/Scripts/merge_xcframeworks.py" merge "$out/$ARTIFACT" "$@"
    python3 "$REPO/Scripts/merge_xcframeworks.py" manifest "$out/$ARTIFACT" > "$out/manifest.txt"
    # -y keeps the macOS framework's symlinks; without it the framework is copied three times.
    (cd "$out" && zip -qry "$ARTIFACT.zip" "$ARTIFACT")
    swift package --package-path "$REPO" compute-checksum "$out/$ARTIFACT.zip" > "$out/checksum.txt"

    say "Built $out/$ARTIFACT.zip"
    printf 'size      %s bytes\n' "$(stat -f %z "$out/$ARTIFACT.zip")"
    printf 'checksum  %s\n' "$(cat "$out/checksum.txt")"
    cat "$out/manifest.txt"
}
