import JavaScriptKit
import Reactivity

/// Observable player state.
///
/// Uses two audio elements, because the spectrum needs Web Audio and Web Audio mutes cross-origin
/// streams without CORS headers:
/// - `analysedElement` loads streams in CORS mode and is routed through `spectrum`;
/// - `plainElement` plays anything, without a spectrum.
/// Every station is tried with the spectrum first. It falls back to the plain element when the CORS
/// load fails (no CORS headers, or a broken stream), when Web Audio is not running, or when the
/// analyser only sees silence (WebKit can play some streams through Web Audio as pure silence).
/// Failed URLs are remembered for the session, so later plays skip the attempt.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
@Reactive
final class AudioPlayer: @unchecked Sendable {
    enum Status: Equatable {
        /// No source
        case idle
        /// Connecting / buffering
        case connecting
        case playing
        case paused
        case failed(String)
    }

    private(set) var status: Status = .idle
    /// Volume in 0...100 (current session only)
    private(set) var volume: Int = 80
    /// Whether the current station plays through the analyser, i.e. the spectrum can be shown.
    private(set) var hasSpectrum = false

    let spectrum = SpectrumAnalyser()
    private let analysedElement = AudioElement(crossOrigin: true)
    private let plainElement = AudioElement()
    @ReactiveIgnored private var usesAnalysedElement = false
    /// Stream URLs that could not play with the spectrum this session (in memory only).
    @ReactiveIgnored private var spectrumFailedURLs: Set<String> = []
    /// How long a stream plays before the silence check
    private static let silenceCheckDelay: Duration = .seconds(3)

    init() {
        plainElement.setVolume(volume)
        spectrum.setVolume(volume)
    }

    var errorMessage: String? {
        if case .failed(let message) = status { return message }
        return nil
    }

    /// Whether the current audio can be shared to a room: only audio routed through the analyser
    /// (CORS stations, with the spectrum) can be captured.
    var canShareAudio: Bool {
        hasSpectrum && status == .playing
    }

    /// The analysed audio as a `MediaStream` for WebRTC; nil before the first CORS station played.
    func shareableAudioStream() -> JSObject? {
        spectrum.captureStream()
    }

    private var activeElement: AudioElement {
        usesAnalysedElement ? analysedElement : plainElement
    }

    /// Consumes audio events from both elements and updates the status.
    /// Call from a long-lived task; ends when it is cancelled.
    func observeEvents() async {
        await withTaskGroup(of: Void.self) { group in
            for element in [analysedElement, plainElement] {
                group.addTask {
                    for await event in element.events() {
                        self.handle(event, from: element)
                    }
                }
            }
        }
    }

    /// Call synchronously from the click handler, before any `await`: Safari only lets Web Audio start
    /// inside a user gesture, so the graph is built (or resumed) here rather than in `play`.
    func prepareForUserGesture() {
        if let audio = analysedElement.audio {
            _ = spectrum.attach(audio)
        }
    }

    /// Plays the given URL and returns once the browser has started (or failed to start) playback;
    /// with the spectrum, only after the silence check.
    /// - Parameter allowsSpectrum: `false` plays it on the plain element directly.
    func play(url: String, allowsSpectrum: Bool = true) async {
        status = .connecting
        if allowsSpectrum, await playWithSpectrum(url: url) {
            return
        }
        await playPlain(url: url)
    }

    /// Returns `true` when done (playing with the spectrum, superseded, or failed for good),
    /// `false` to fall back to the plain element.
    private func playWithSpectrum(url: String) async -> Bool {
        guard !spectrumFailedURLs.contains(url), let audio = analysedElement.audio, spectrum.attach(audio) else {
            return false
        }
        activate(analysed: true)
        do {
            try await analysedElement.play(url: url)
        } catch .interrupted {
            // Superseded by a newer play request, which owns the status from now on
            return true
        } catch .notAllowed {
            guard !Task.isCancelled else { return true }
            status = .failed(AudioElement.PlaybackError.notAllowed.message)
            return true
        } catch {
            guard !Task.isCancelled else { return true }
            // Most likely the stream sends no CORS headers
            spectrumFailedURLs.insert(url)
            return false
        }

        // Web Audio was not allowed to start: the routed element would stay silent. Not remembered,
        // since the next click may well start it.
        guard spectrum.isRunning else { return false }
        hasSpectrum = true

        try? await Task.sleep(for: Self.silenceCheckDelay)
        guard !Task.isCancelled, usesAnalysedElement, analysedElement.source == url, status == .playing,
            spectrum.isSilent()
        else { return true }
        spectrumFailedURLs.insert(url)
        status = .connecting
        return false
    }

    private func playPlain(url: String) async {
        activate(analysed: false)
        do {
            try await plainElement.play(url: url)
        } catch .interrupted {
            // Superseded by a newer play request, which owns the status from now on
        } catch {
            guard !Task.isCancelled else { return }
            status = .failed(error.message)
        }
    }

    func pause() {
        activeElement.pause()
        status = .paused
    }

    func stop() {
        analysedElement.stop()
        plainElement.stop()
        hasSpectrum = false
        status = .idle
    }

    func setVolume(_ newValue: Int) {
        let clamped = min(max(newValue, 0), 100)
        guard clamped != volume else { return }
        volume = clamped
        plainElement.setVolume(clamped)
        spectrum.setVolume(clamped)
    }

    /// Switches the active element, stopping the other one so its events are dropped.
    private func activate(analysed: Bool) {
        if analysed != usesAnalysedElement {
            activeElement.stop()
            usesAnalysedElement = analysed
        }
        if !analysed {
            hasSpectrum = false
        }
    }

    private func handle(_ event: AudioElement.Event, from element: AudioElement) {
        guard element === activeElement else { return }
        switch event {
        case .playing:
            status = .playing
        case .paused:
            if element.isPaused && status != .idle { status = .paused }
        case .buffering:
            if status == .playing { status = .connecting }
        case .ended:
            status = .paused
        case .failed(let message):
            status = .failed(message)
        }
    }
}
