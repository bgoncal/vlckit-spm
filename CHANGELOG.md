# Changelog

## 3.7.401

The Apple TV framework is now built from VideoLAN's source with our patches. iOS and macOS stay
VideoLAN's binaries, unchanged.

- **Sound on a wireless speaker pauses and resumes with the picture** (`patches/libvlc/9001`).
  On an Apple TV playing through HomePods, pausing stopped the picture while the sound went on
  for a couple of seconds, and after resuming or seeking the sound took a couple of seconds to
  come back. On a route with an AirPlay port, or with half a second of delay or more, VLC now
  plays through `AVSampleBufferAudioRenderer`, as VLC 4 does, instead of a real-time audio unit.
  Every other route plays as before. `--audiounit-ios-samplebuffer=0` turns it off, `=1` uses
  it everywhere. Proved on the simulator only; not yet heard on HomePods.
- **The Apple TV framework runs on tvOS 15 and later** (`patches/vlckit/0001`). VideoLAN's goes
  down to tvOS 10.2; Xcode 27 builds for 15 at the lowest.

## 3.7.400

VideoLAN's VLCKit 3.7.4 (libvlc 3.0.24), unchanged: MobileVLCKit for iOS, TVVLCKit for tvOS and
VLCKit for macOS in one xcframework. No patches.

Since 3.6.0, the last version the package we used before carried, VideoLAN moved libvlc from
3.0.21 to 3.0.24, fixed a crash on a missing address, and stopped shipping bitcode in the tvOS
binary (38 MB on a device, down from 177 MB).
