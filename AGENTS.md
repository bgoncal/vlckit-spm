# AGENTS.md — vlckit-spm

Our Swift package of VLCKit. `README.md` says what it is and how versions are numbered;
`patches/README.md` says how to write a patch. This file is what an agent on Bruno's Mac needs
on top of those.

## Who uses it

homeTV (`homeTV Ecosystem/HomeTV`), product `VLCKitSPM`, following the branch `patched`. VLC is
one of homeTV's player engines; a patched build changes playback there, so a new commit reaches
the app only when homeTV's `Package.resolved` is moved to it, through that repo's own gate.

## Where work goes

Bruno, 27 Dec 2026: improvements are committed straight to `patched`, without pull requests,
and each one is then sent to homeTV's `main`. `main` here stays VideoLAN's releases, unchanged.
Work on `patched`; when `upstream.env` moves to a new VideoLAN release, do that on `main` and
merge `main` into `patched`.

## Where the large files go

Never into the repository. Set `VLCKIT_WORK` for every script:

```bash
export VLCKIT_WORK=/Volumes/NMVe/Scratch/$(date +%F)-vlckit-<task>
```

- Official packaging needs about 4 GB there. Delete the folder when the release is out.
- A from-source build needs far more and an hour per platform. Keep its folder while a patch
  is being worked on, because the libvlc checkout inside it is the slow part, then delete it.
- `xcodebuild` on the package: `-derivedDataPath /Volumes/NMVe/Builds/vlckit-dd`
  `-clonedSourcePackagesDirPath /Volumes/NMVe/Builds/vlckit-spm`.

## Building from source on a shared machine

The build uses every core for an hour. Other sessions gate on load, so run it politely:

```bash
MAKE_JOBS=4 nice -n 10 Scripts/build-from-source.sh tvos
```

VLCKit's script runs with a bare `PATH` and builds the tools it misses. Set
`VLC_PATH=/opt/homebrew/bin` to let it use Homebrew's instead. GNU make 4.4 or newer is required
(`brew install make`, installed here 27 Dec 2026): with macOS's make 3.81 the build dies nine
minutes in with "read jobs pipe: Resource temporarily unavailable".

## Releasing

1. `Scripts/package-official.sh` or `Scripts/build-from-source.sh <platforms>`.
2. Prove the xcframework before it is public: build a package that takes it by `path:` and
   imports `VLCKitSPM`, for tvOS, iOS and macOS, device and simulator. For a patched build,
   also play something with it in homeTV.
3. Add the version to `CHANGELOG.md` and commit.
4. `Scripts/release.sh <version>`. It uploads the zip, points `Package.swift` at it, commits,
   tags and pushes the branch you are on. It needs a clean tree.
5. Move homeTV to the new commit: in its checkout, set the `vlckit-spm` revision in
   `Package.resolved` to the tip of `patched`, run its gate, push to its `main`.

A release is never replaced. A wrong one is followed by the next number.

## Traps

- **The repository is public and must stay so.** SwiftPM downloads the binary from the
  release without credentials, on Esteira and Xcode Cloud too, and the LGPL asks that the
  source of a modified VLCKit be available to whoever gets the app. Nothing private goes in
  here: no app code, no keys, no stream addresses in a patch or a commit message.
- **`xcodebuild -create-xcframework` cannot join the three frameworks**: they have different
  names. `Scripts/merge_xcframeworks.py` copies the slice folders and writes the joined
  `Info.plist`.
- **A libvlc patch that fails to apply does not stop VLCKit's script** when the libvlc checkout
  already exists; it builds without it. `build-from-source.sh` counts the applied patches after
  the build and refuses the result if one is missing.
- **VideoLAN does not publish every version for every platform.** 3.7.5 exists for iOS only.
  `upstream.env` moves when all three platforms have the release, or when the reason to move
  is written in `CHANGELOG.md`.
- **The iOS binary still carries armv7 and armv7s.** homeTV strips them at build time
  (`scripts/strip-foreign-architectures.sh` there). An unchanged release keeps VideoLAN's file
  as it is.
