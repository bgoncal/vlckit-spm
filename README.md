# vlckit-spm

VLCKit as a Swift package, for iOS, tvOS and macOS, with room for our own fixes.

VideoLAN publishes VLCKit as `.tar.xz` archives for CocoaPods and has no Swift package. This
repository packages those binaries for SwiftPM, and can also build VLCKit from VideoLAN's source
with the patches kept in `patches/`.

```swift
.package(url: "https://github.com/bgoncal/vlckit-spm", exact: "3.7.400")
```

Product: `VLCKitSPM`. `import VLCKitSPM` gives each platform its own framework: `MobileVLCKit`
on iOS, `TVVLCKit` on tvOS, `VLCKit` on macOS.

## Versions

The version says which VideoLAN release the binary is, and whether it carries our patches:

| Version | What it is |
|---|---|
| `3.7.400` | VideoLAN's VLCKit 3.7.4 (libvlc 3.0.24), unchanged |
| `3.7.401`, `3.7.402`… | VLCKit 3.7.4 built from source with the patches in `patches/` at that tag |
| `3.7.500` | VideoLAN's 3.7.5, unchanged, when it exists for every platform |

So the last two digits are ours and everything before them is VideoLAN's. Pin `exact:`. A patched
build changes how video plays, and should arrive in an app because somebody chose it.

`CHANGELOG.md` says what each version changed. `manifests/<version>.txt` lists the SHA-256 of every
framework binary in that release.

## An unchanged release is VideoLAN's binary, byte for byte

`Scripts/package-official.sh` downloads the three archives named in `upstream.env`, refuses any
that does not match the SHA-256 VideoLAN lists in its own podspecs, and joins the three
xcframeworks into one. Nothing is compiled or re-signed. To check a release yourself, run the
script and compare its `manifest.txt` with the one in `manifests/`.

## Changing VLC

A fix is a patch file, not a fork to keep in step:

- `patches/vlckit/` holds patches to VLCKit, the Objective-C layer
  (<https://code.videolan.org/videolan/VLCKit>).
- `patches/libvlc/` holds patches to libvlc, the player underneath
  (<https://code.videolan.org/videolan/vlc>, branch `3.0.x`).

`patches/README.md` explains how to write one. Then:

```bash
Scripts/build-from-source.sh tvos      # builds TVVLCKit with the patches; iOS and macOS stay VideoLAN's
Scripts/release.sh 3.7.401
```

A from-source build of one platform compiles libvlc and every library under it, and takes about
an hour. Name only the platforms the patch is for.

## Licence

VLCKit and libvlc are free software under the GNU Lesser General Public License, version 2.1 or
later (`LICENSE`). The complete source of every binary released here is VideoLAN's source at the
tag in `upstream.env`, plus the patches in `patches/` at the release's tag, built by
`Scripts/build-from-source.sh`.
