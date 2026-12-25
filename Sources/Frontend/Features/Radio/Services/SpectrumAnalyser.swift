import JavaScriptKit

/// Web Audio graph behind the spectrum visualizer:
/// `<audio crossorigin>` → MediaElementAudioSourceNode → AnalyserNode → GainNode (volume) → speakers.
///
/// - Only CORS-enabled streams may go through it: the browser mutes any other cross-origin audio
///   routed into Web Audio, so `AudioPlayer` plays those on a separate, plain element.
/// - An element can be attached only once (`createMediaElementSource` cannot be undone), so the
///   graph is built lazily on the first CORS play — after a click, as autoplay rules require.
/// - Also used in Safari / iOS. Known WebKit limits are handled by `AudioPlayer` (HLS is never
///   routed here on WebKit; a graph that cannot start, or plays pure silence, falls back to plain
///   playback). Accepted trade-offs there: iOS's silent switch mutes Web Audio, and playback may
///   stop in the background or after interruptions.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
final class SpectrumAnalyser: @unchecked Sendable {
    private struct Graph {
        let context: JSObject
        let analyser: JSObject
        let gain: JSObject
        let bins: JSTypedArray<UInt8>
        let sampleRate: Double
    }

    /// Frequency range shown by the bars, in Hz.
    private static let lowestFrequency = 40.0
    private static let highestFrequency = 16_000.0

    private var graph: Graph?
    /// Taps the analyser output into a `MediaStream` for room sharing; created on first use.
    private var captureDestination: JSObject?
    /// Building the graph failed once; never retried, playback then always uses the plain element.
    private var didFail = false
    private var volume = 0.8
    /// Bin index where each bar starts, plus a final end index; rebuilt when the bar count changes.
    private var bandEdges: [Int] = []

    /// `webkitAudioContext`: Safari before 14.1
    private static var contextClass: JSFunction? {
        JSObject.global.AudioContext.function ?? JSObject.global.webkitAudioContext.function
    }

    /// Whether the audio is actually flowing (not "suspended" by autoplay rules or "interrupted" on iOS).
    var isRunning: Bool {
        graph?.context["state"].string == "running"
    }

    /// Routes `audio` through the analyser, building the graph on first use.
    /// Always pass the same element (the one reserved for CORS streams). Returns whether the graph is ready.
    func attach(_ audio: JSObject) -> Bool {
        if let graph {
            _ = graph.context.resume!()
            return true
        }
        guard !didFail, let contextClass = Self.contextClass else {
            return false
        }
        do {
            let context = contextClass.new()
            guard let source = try context.throwing.createMediaElementSource!(audio).object,
                let analyser = try context.throwing.createAnalyser!().object,
                let gain = try context.throwing.createGain!().object
            else {
                didFail = true
                return false
            }
            analyser["fftSize"] = .number(2048)
            analyser["smoothingTimeConstant"] = .number(0.75)
            gain["gain"].object?["value"] = .number(volume)
            _ = try source.throwing.connect!(analyser)
            _ = try analyser.throwing.connect!(gain)
            _ = try gain.throwing.connect!(context["destination"])

            let binCount = Int(analyser["frequencyBinCount"].number ?? 1024)
            graph = Graph(
                context: context,
                analyser: analyser,
                gain: gain,
                bins: JSTypedArray<UInt8>(length: binCount),
                sampleRate: context["sampleRate"].number ?? 48_000
            )
            _ = context.resume!()
            return true
        } catch {
            didFail = true
            return false
        }
    }

    /// The analysed audio as a `MediaStream` (one audio track), for sending over WebRTC.
    /// Tapped before the volume gain, so the local volume does not change what listeners hear.
    /// The stream lives as long as the graph: it follows station switches, and is silent while the
    /// plain element (non-CORS stations) plays. Nil when the graph is not built.
    func captureStream() -> JSObject? {
        if let captureDestination {
            return captureDestination["stream"].object
        }
        guard let graph,
            let destination = try? graph.context.throwing.createMediaStreamDestination!().object
        else { return nil }
        guard (try? graph.analyser.throwing.connect!(destination)) != nil else { return nil }
        captureDestination = destination
        return destination["stream"].object
    }

    /// Volume in 0...100, applied after the analyser so the bars do not depend on it.
    func setVolume(_ newValue: Int) {
        volume = Double(min(max(newValue, 0), 100)) / 100
        graph?.gain["gain"].object?["value"] = .number(volume)
    }

    /// Whether the analyser currently sees no signal at all. Real audio — even quiet noise — never
    /// yields an all-zero spectrum, so this means the browser feeds Web Audio silence.
    func isSilent() -> Bool {
        guard let graph else { return true }
        _ = graph.analyser.getByteFrequencyData!(graph.bins.jsObject)
        return graph.bins.withUnsafeBytes { bins in
            !bins.contains { $0 != 0 }
        }
    }

    /// Current level of each bar in 0...1, on a logarithmic frequency scale.
    /// Empty when the graph is not built.
    func levels(barCount: Int) -> [Double] {
        guard let graph, barCount > 0 else { return [] }
        _ = graph.analyser.getByteFrequencyData!(graph.bins.jsObject)
        if bandEdges.count != barCount + 1 {
            bandEdges = Self.bandEdges(barCount: barCount, binCount: graph.bins.length, sampleRate: graph.sampleRate)
        }

        return graph.bins.withUnsafeBytes { bins in
            var result = [Double](repeating: 0, count: barCount)
            for bar in 0..<barCount {
                var peak: UInt8 = 0
                for index in bandEdges[bar]..<bandEdges[bar + 1] {
                    peak = max(peak, bins[index])
                }
                // Treble carries less energy than bass: tilt it up a little so the bars look balanced
                let tilt = 1 + 0.35 * Double(bar) / Double(barCount)
                result[bar] = min(1, Double(peak) / 255 * tilt)
            }
            return result
        }
    }

    /// Splits the FFT bins into `barCount` log-spaced bands; every band holds at least one bin.
    private static func bandEdges(barCount: Int, binCount: Int, sampleRate: Double) -> [Int] {
        let nyquist = sampleRate / 2
        let high = min(highestFrequency, nyquist)
        // `pow` would need libc; the edges are computed rarely, so JS `Math.pow` is fine
        let ratio = JSObject.global.Math.object?.pow?(high / lowestFrequency, 1 / Double(barCount)).number ?? 1

        var edges: [Int] = []
        var frequency = lowestFrequency
        var previous = -1
        for _ in 0...barCount {
            let index = min(binCount, Int(frequency / nyquist * Double(binCount)))
            let edge = min(binCount, max(index, previous + 1))
            edges.append(edge)
            previous = edge
            frequency *= ratio
        }
        return edges
    }
}
