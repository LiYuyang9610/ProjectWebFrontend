import Reactivity

/// Observable player state.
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

    private let element = AudioElement()

    init() {
        element.setVolume(volume)
    }

    var errorMessage: String? {
        if case .failed(let message) = status { return message }
        return nil
    }

    /// Consumes audio events and updates the status. Call from a long-lived task; ends when it is cancelled.
    func observeEvents() async {
        for await event in element.events() {
            handle(event)
        }
    }

    /// Plays the given URL and returns once the browser has started (or failed to start) playback.
    func play(url: String) async {
        status = .connecting
        do {
            try await element.play(url: url)
        } catch .interrupted {
            // Superseded by a newer play request, which owns the status from now on
        } catch {
            guard !Task.isCancelled else { return }
            status = .failed(error.message)
        }
    }

    func pause() {
        element.pause()
        status = .paused
    }

    func stop() {
        element.stop()
        status = .idle
    }

    func setVolume(_ newValue: Int) {
        let clamped = min(max(newValue, 0), 100)
        guard clamped != volume else { return }
        volume = clamped
        element.setVolume(clamped)
    }

    private func handle(_ event: AudioElement.Event) {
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
