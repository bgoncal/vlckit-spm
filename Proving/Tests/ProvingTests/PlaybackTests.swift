#if os(tvOS) || os(iOS)
import XCTest
import VLCKitSPM

/// Plays a tone through each of the audio outputs and reads what VLC logged.
///
/// It cannot hear. What it proves is that an output opens, that playing, pausing, resuming and
/// seeking leave the film's clock where they should, that VLC's core does not reject the delay
/// the output reports (the "playback way too late" loop that means no sound), and that stopping
/// returns. Whether the sound is in step on a wireless speaker is proved on the device.
final class PlaybackTests: XCTestCase {
    func testAudioUnitIsTheOutputOnAnOrdinaryRoute() throws {
        let session = try Session(options: [])
        defer { session.stop() }

        try session.waitForLog("AudioUnit output successfully opened", within: 15)
        XCTAssertEqual(session.log.count(of: "sample-buffer output opened"), 0)
        try session.assertPlaysInRealTime()
    }

    func testSampleBufferOutputPlaysPausesResumesAndSeeks() throws {
        let session = try Session(options: ["--audiounit-ios-samplebuffer=1"])
        defer { session.stop() }

        try session.waitForLog("sample-buffer output opened", within: 15)
        try session.assertPlaysInRealTime()

        session.player.pause()
        session.spin(0.7)
        let paused = session.seconds
        session.spin(2)
        XCTAssertEqual(session.seconds, paused, accuracy: 0.3, "the clock moved while paused")

        session.player.play()
        session.spin(1)
        try session.assertPlaysInRealTime()

        session.player.time = VLCTime(int: 40_000)
        session.spin(3)
        XCTAssertEqual(session.seconds, 43, accuracy: 2.5, "the seek did not land")

        // The output logs how far its clock is from its schedule every ten seconds.
        try session.waitForLog("sample-buffer clock is", within: 15)
        let offsets = session.log.clockOffsets
        print("PROVING sample-buffer clock offsets (us):", offsets)
        for offset in offsets {
            XCTAssertLessThan(abs(offset), 100_000, "the clock is \(offset) us from its schedule")
        }

        let late = session.log.count(of: "playback way too late")
        let early = session.log.count(of: "playback way too early")
        print("PROVING way too late: \(late), way too early: \(early)")
        XCTAssertLessThanOrEqual(late, 1, "VLC's core keeps rejecting the delay reported")
        XCTAssertEqual(session.log.count(of: "reporting its schedule"), 0)
        XCTAssertEqual(session.log.count(of: "sample-buffer renderer failed"), 0)
    }
}

private final class Log: NSObject, VLCLogging {
    var level: VLCLogLevel = .debug
    private let lock = NSLock()
    private var lines: [String] = []

    func handleMessage(_ message: String, logLevel: VLCLogLevel, context: VLCLogContext?) {
        lock.lock()
        lines.append(message)
        lock.unlock()
    }

    var all: [String] {
        lock.lock()
        defer { lock.unlock() }
        return lines
    }

    func count(of text: String) -> Int { all.filter { $0.contains(text) }.count }

    /// The numbers in "sample-buffer clock is N us from its schedule".
    var clockOffsets: [Int] {
        all.compactMap { line in
            guard let range = line.range(of: "sample-buffer clock is ") else { return nil }
            return Int(line[range.upperBound...].prefix { $0 == "-" || $0.isNumber })
        }
    }
}

private final class Session {
    let log = Log()
    let library: VLCLibrary
    let player: VLCMediaPlayer

    init(options: [String]) throws {
        let clip = try XCTUnwrap(Bundle.module.url(forResource: "tone", withExtension: "mp4"))
        library = VLCLibrary(options: options)
        library.loggers = [log]
        player = VLCMediaPlayer(library: library)
        player.media = VLCMedia(url: clip)
        player.play()
    }

    var seconds: Double { Double(player.time.intValue) / 1000 }

    /// VLCKit reports on the main queue, so waiting means running it.
    func spin(_ duration: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(duration))
    }

    func waitForLog(_ text: String, within limit: TimeInterval) throws {
        let deadline = Date().addingTimeInterval(limit)
        while log.count(of: text) == 0 {
            if Date() > deadline {
                let tail = log.all.suffix(40).joined(separator: "\n")
                XCTFail("no \"\(text)\" in VLC's log after \(limit) s. Its last lines:\n\(tail)")
                throw XCTSkip("stopped at the missing line")
            }
            spin(0.2)
        }
    }

    func assertPlaysInRealTime(file: StaticString = #filePath, line: UInt = #line) throws {
        spin(1.5)
        let before = seconds
        spin(4)
        XCTAssertEqual(seconds - before, 4, accuracy: 1, "four seconds did not play in four", file: file, line: line)
    }

    func stop() {
        let started = Date()
        player.stop()
        XCTAssertLessThan(Date().timeIntervalSince(started), 5, "stopping took too long")
        // What the audio output and VLC's synchronisation said, for whoever reads the run.
        for line in log.all where Self.worthPrinting.contains(where: line.contains) {
            print("PROVING vlc:", line)
        }
    }

    private static let worthPrinting = [
        "sample-buffer", "AudioUnit output", "playback", "sampling", "underrun", "timing screwed",
        "buffer too", "device has a latency"
    ]
}
#endif
