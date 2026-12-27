#!/bin/bash
# Packages VideoLAN's own binaries, unchanged, as one xcframework for SwiftPM.
#
#     Scripts/package-official.sh
#
# Downloads the three archives pinned in upstream.env (iOS, tvOS, macOS), checks each against
# VideoLAN's SHA-256, joins them and zips the result into $VLCKIT_WORK/out. Nothing is compiled
# and no binary is modified: out/manifest.txt lists the SHA-256 of every framework binary, and
# those are the hashes of the files inside VideoLAN's archives.
#
# Publish the result with Scripts/release.sh.

. "$(dirname "$0")/common.sh"

say "Fetching VideoLAN's VLCKit $VLCKIT_VERSION binaries"
ios=$(fetch_official ios)
tvos=$(fetch_official tvos)
macos=$(fetch_official macos)

assemble "$ios" "$tvos" "$macos"
