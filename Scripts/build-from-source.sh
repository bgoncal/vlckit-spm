#!/bin/bash
# Builds VLCKit from VideoLAN's source with the patches in patches/, for the platforms named,
# and packages it as one xcframework for SwiftPM.
#
#     Scripts/build-from-source.sh [tvos] [ios] [macos]      (default: tvos)
#
# A platform that is not named is filled in with VideoLAN's own unchanged binary, so the
# package always covers iOS, tvOS and macOS. Patch only what needs patching: a full build of
# one platform compiles libvlc and every library under it, and takes about half an hour.
#
# What it does:
#   1. Clones https://code.videolan.org/videolan/VLCKit.git at the tag in upstream.env.
#   2. Applies patches/vlckit/*.patch to VLCKit (git am).
#   3. Copies patches/libvlc/*.patch beside VLCKit's own libvlc patches. VLCKit's build script
#      applies all of them, in name order, to the libvlc commit it pins.
#   4. Runs VLCKit's buildMobileVLCKit.sh, the script VideoLAN's own CI runs.
#   5. Joins the result with the official binaries of the other platforms.
#
# Environment:
#   VLCKIT_WORK          where sources and build output go (default: .work in the repository).
#   VLCKIT_DERIVED_DATA  where Xcode keeps its intermediate files (default: $VLCKIT_WORK/DerivedData).
#   MAKE_JOBS            parallel compile jobs (default: VLCKit's own, cores + 1).
#
# Publish the result with Scripts/release.sh.

. "$(dirname "$0")/common.sh"

platforms=("$@")
[ ${#platforms[@]} -gt 0 ] || platforms=(tvos)
for platform in "${platforms[@]}"; do
    case $platform in ios|tvos|macos) ;; *) die "unknown platform '$platform' (ios, tvos, macos)" ;; esac
done

wants() { local p; for p in "${platforms[@]}"; do [ "$p" = "$1" ] && return 0; done; return 1; }

# libvlc's build needs GNU make 4.4 or newer. macOS ships 3.81, whose job server breaks under
# the ninja that libvlc's cmake and meson libraries use ("read jobs pipe: Resource temporarily
# unavailable"), nine minutes in. VLCKit's script puts $VLC_PATH ahead of /usr/bin, so a folder
# holding `make` there is enough.
gnu_make=$(command -v gmake || true)
[ -n "$gnu_make" ] || die "GNU make 4.4+ is needed: brew install make"
make_version=$("$gnu_make" --version | sed -n '1s/^GNU Make \([0-9]*\)\.\([0-9]*\).*/\1 \2/p')
read -r make_major make_minor <<< "$make_version"
[ "${make_major:-0}" -gt 4 ] || { [ "${make_major:-0}" -eq 4 ] && [ "${make_minor:-0}" -ge 4 ]; } \
    || die "$gnu_make is too old; GNU make 4.4+ is needed: brew upgrade make"
mkdir -p "$WORK/tools"
ln -sf "$gnu_make" "$WORK/tools/make"
# Only make. Every other tool is built by libvlc at the version it pins; newer ones from
# Homebrew break the build (AGENTS.md, "Building from source on a shared machine").
export VLC_PATH="$WORK/tools${VLC_PATH:+:$VLC_PATH}"

source_dir=$WORK/source/VLCKit

say "Checking out VLCKit $VLCKIT_SOURCE_TAG"
if [ ! -d "$source_dir/.git" ]; then
    mkdir -p "$(dirname "$source_dir")"
    git clone https://code.videolan.org/videolan/VLCKit.git "$source_dir"
fi
git -C "$source_dir" fetch --tags origin
git -C "$source_dir" am --abort 2>/dev/null || true
git -C "$source_dir" checkout -q -f -B build "refs/tags/$VLCKIT_SOURCE_TAG"
# Leaves libvlc/vlc (git-ignored upstream) alone: it is the hour-long part, and VLCKit's
# script resets it to the pinned commit and re-applies the patches on every run.
git -C "$source_dir" clean -q -fd -- libvlc/patches

shopt -s nullglob
vlckit_patches=("$REPO"/patches/vlckit/*.patch)
libvlc_patches=("$REPO"/patches/libvlc/*.patch)
shopt -u nullglob

if [ ${#vlckit_patches[@]} -gt 0 ]; then
    say "Applying ${#vlckit_patches[@]} patch(es) to VLCKit"
    git -C "$source_dir" -c user.name=vlckit-spm -c user.email=vlckit-spm@localhost \
        am --3way "${vlckit_patches[@]}"
fi
if [ ${#libvlc_patches[@]} -gt 0 ]; then
    say "Adding ${#libvlc_patches[@]} patch(es) to libvlc"
    cp "${libvlc_patches[@]}" "$source_dir/libvlc/patches/"
fi

built=()
for platform in "${platforms[@]}"; do
    case $platform in
        tvos)  flags=-ft; name=TVVLCKit;     target=$TVOS_DEPLOYMENT_TARGET ;;
        ios)   flags=-f;  name=MobileVLCKit; target=$IOS_DEPLOYMENT_TARGET ;;
        macos) flags=-x;  name=VLCKit;       target=$MACOS_DEPLOYMENT_TARGET ;;
    esac
    # Both are read by VLCKit's script through patches/vlckit/0001.
    export VLCKIT_DEPLOYMENT_TARGET=$target
    export VLCKIT_DERIVED_DATA=${VLCKIT_DERIVED_DATA:-$WORK/DerivedData}
    say "Building $name from source (log: $WORK/build-$platform.log)"
    (cd "$source_dir" && rm -rf "build/$name.xcframework" && ./buildMobileVLCKit.sh "$flags") \
        > "$WORK/build-$platform.log" 2>&1 \
        || die "$name did not build. See $WORK/build-$platform.log"
    [ -d "$source_dir/build/$name.xcframework" ] || die "$name.xcframework was not produced"
    # On a libvlc checkout that already exists, VLCKit's script does not stop when a patch
    # fails to apply: it builds what it has. Count the commits to know every patch is in.
    pinned=$(sed -n 's/^TESTEDHASH="\([0-9a-f]*\)".*/\1/p' "$source_dir/buildMobileVLCKit.sh")
    expected=$(find "$source_dir/libvlc/patches" -name '*.patch' | wc -l | tr -d ' ')
    applied=$(git -C "$source_dir/libvlc/vlc" rev-list --count "$pinned..HEAD")
    [ "$applied" = "$expected" ] \
        || die "libvlc has $applied of $expected patches applied; fix the failing patch and build again"
    # The next platform's build empties build/, so keep this one aside.
    rm -rf "$WORK/built/$platform"
    mkdir -p "$WORK/built/$platform"
    cp -R "$source_dir/build/$name.xcframework" "$WORK/built/$platform/"
    built+=("$WORK/built/$platform/$name.xcframework")
done

for platform in ios tvos macos; do
    if ! wants "$platform"; then
        say "Taking VideoLAN's own binary for $platform"
        built+=("$(fetch_official "$platform")")
    fi
done

assemble "${built[@]}"
