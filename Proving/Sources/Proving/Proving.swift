import VLCKitSPM

/// Touches the classes an app uses, so every platform's framework has to be found and linked.
public func vlcVersion() -> String {
    let player = VLCMediaPlayer()
    _ = player.isPlaying
    return VLCLibrary.shared().version
}
