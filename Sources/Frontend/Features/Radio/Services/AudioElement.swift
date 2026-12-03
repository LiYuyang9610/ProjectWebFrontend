import JavaScriptKit
import JavaScriptEventLoop

/// Wrapper around the browser's `HTMLAudioElement` (pure JS bridging, no app state).
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
final class AudioElement: @unchecked Sendable {
    enum Event: Sendable {
        case playing
        case paused
        case buffering
        case ended
        case failed(String)
    }

    enum PlaybackError: Error {
        /// Interrupted by a new load request (switching stations) — expected
        case interrupted
        case notAllowed
        case notSupported
        case unavailable
        case other(String)

        var message: String {
            switch self {
            case .interrupted: return "Playback was interrupted"
            case .notAllowed: return "The browser blocked autoplay. Press play again."
            case .notSupported: return "The browser does not support this station's audio format or URL"
            case .unavailable: return "Audio playback is not supported by this browser"
            case .other(let message): return "Playback failed: \(message)"
            }
        }
    }

    /// The underlying `HTMLAudioElement`, for routing it into Web Audio (see `SpectrumAnalyser`).
    let audio: JSObject?
    private(set) var source: String?
    /// True while `play(url:)` awaits the start of playback; start failures are reported by `play`
    /// itself, so `error` events in that window are dropped (lets `AudioPlayer` fall back silently).
    /// A counter, not a flag: a new `play` can start before the previous one has returned.
    private var pendingStarts = 0

    /// - Parameter crossOrigin: Loads streams in CORS mode (`crossorigin="anonymous"`), which Web Audio
    ///   analysis requires. Streams without CORS headers then fail to load instead of playing.
    init(crossOrigin: Bool = false) {
        audio = JSObject.global.Audio.function?.new()
        audio?["preload"] = "none"
        if crossOrigin {
            audio?["crossOrigin"] = "anonymous"
        }
    }

    /// Whether the element is currently paused (filters stale pause events when switching sources).
    var isPaused: Bool {
        audio?["paused"].boolean ?? true
    }

    /// Stream of audio events. Only emits while a source is set; events caused by `stop()` are dropped.
    /// DOM listeners are removed once the consuming task is cancelled.
    func events() -> AsyncStream<Event> {
        guard let audio else { return AsyncStream { $0.finish() } }
        return audio.events(named: ["playing", "pause", "waiting", "ended", "error"]) { name in
            guard self.source != nil else { return nil }
            if name == "error" && self.pendingStarts > 0 { return nil }
            return self.map(name)
        }
    }

    /// Loads and plays the given URL, awaiting the result of the browser's `play()`.
    func play(url: String) async throws(PlaybackError) {
        guard let audio else { throw .unavailable }
        source = url
        audio["src"] = .string(url)

        guard let object = audio.play!().object, let promise = JSPromise(object) else { return }
        pendingStarts += 1
        defer { pendingStarts -= 1 }
        do {
            _ = try await promise.value()
        } catch {
            switch error.errorName ?? "" {
            case "AbortError": throw .interrupted
            case "NotAllowedError": throw .notAllowed
            case "NotSupportedError": throw .notSupported
            default: throw .other(error.errorMessage)
            }
        }
    }

    func pause() {
        _ = audio?.pause!()
    }

    /// Stops playback and drops the stream connection.
    func stop() {
        guard let audio else { return }
        source = nil
        _ = audio.pause!()
        _ = audio.removeAttribute!("src")
        _ = audio.load!()
    }

    /// Volume in 0...100
    func setVolume(_ volume: Int) {
        audio?["volume"] = .number(Double(min(max(volume, 0), 100)) / 100)
    }

    // MARK: - Private

    private func map(_ name: String) -> Event? {
        switch name {
        case "playing": return .playing
        case "pause": return .paused
        case "waiting": return .buffering
        case "ended": return .ended
        case "error": return .failed(mediaErrorMessage())
        default: return nil
        }
    }

    private func mediaErrorMessage() -> String {
        let code = audio?["error"].object?["code"].number.map { Int($0) } ?? 0
        switch code {
        case 1: return "Playback was aborted"
        case 2: return "Network error: could not connect to the station"
        case 3: return "Failed to decode the audio"
        case 4: return "The station URL is unavailable or its format is not supported"
        default: return "This station cannot be played right now"
        }
    }
}
