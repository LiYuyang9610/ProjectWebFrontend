import ElementaryUI
import JavaScriptKit

/// Live spectrum bars of the current station, drawn on a canvas.
@View
struct SpectrumView {
    var player: AudioPlayer

    var body: some View {
        canvas(
            .id(SpectrumRenderer.canvasID),
            .class("block h-full w-full"),
            .custom(name: "aria-hidden", value: "true")
        ) {}
        .task { [spectrum = player.spectrum] in
            await SpectrumRenderer(spectrum: spectrum).run()
        }
    }
}

/// Draws the spectrum every animation frame until its task is cancelled (the view disappears).
///
/// Drawing deliberately bypasses ElementaryUI's reactive state: re-rendering the DOM 60 times a
/// second would be far too expensive, so the canvas is painted directly through the 2D context.
struct SpectrumRenderer {
    static let canvasID = "now-playing-spectrum"

    private static let barCount = 32
    /// Gap between bars and height of the falling peak caps, in CSS pixels
    private static let gap = 3.0
    private static let capHeight = 2.0
    /// How far peak caps fall per frame, as a fraction of the height
    private static let capFallPerFrame = 0.012
    /// With reduced motion, only every n-th frame is drawn (~10 fps)
    private static let reducedMotionFrameStride = 6

    let spectrum: SpectrumAnalyser

    func run() async {
        var peaks = [Double](repeating: 0, count: Self.barCount)
        var frame = 0
        let reducedMotion = Browser.prefersReducedMotion

        while !Task.isCancelled {
            await Browser.nextAnimationFrame()
            frame += 1
            if reducedMotion && frame % Self.reducedMotionFrameStride != 0 { continue }
            // The canvas may not be in the DOM yet on the first frames
            guard let canvas = Browser.element(id: Self.canvasID),
                let context = canvas.getContext?("2d").object
            else { continue }
            draw(spectrum.levels(barCount: Self.barCount), peaks: &peaks, canvas: canvas, context: context)
        }
    }

    private func draw(_ levels: [Double], peaks: inout [Double], canvas: JSObject, context: JSObject) {
        // Match the backing store to the displayed size, so bars stay sharp on HiDPI screens
        let scale = Browser.window.devicePixelRatio.number ?? 1
        let width = ((canvas.clientWidth.number ?? 0) * scale).rounded()
        let height = ((canvas.clientHeight.number ?? 0) * scale).rounded()
        if canvas.width.number != width { canvas.width = .number(width) }
        if canvas.height.number != height { canvas.height = .number(height) }

        _ = context.clearRect!(0, 0, width, height)
        guard levels.count == Self.barCount, width > 0, height > 0 else { return }

        // Brand colors from resources/style.css (canvas cannot read CSS variables directly)
        let isDark = Browser.hasRootClass("dark")
        guard let gradient = context.createLinearGradient!(0, height, 0, 0).object else { return }
        _ = gradient.addColorStop!(0, isDark ? "#a76cf7" : "#8f45ee")  // brand-400 / brand-500
        _ = gradient.addColorStop!(1, isDark ? "#e879f9" : "#d946ef")  // fuchsia-400 / fuchsia-500
        context.fillStyle = .object(gradient)

        let gap = Self.gap * scale
        let capHeight = Self.capHeight * scale
        let barWidth = (width - gap * Double(Self.barCount - 1)) / Double(Self.barCount)
        guard barWidth > 0 else { return }

        for (index, level) in levels.enumerated() {
            let x = Double(index) * (barWidth + gap)
            // Keep a thin baseline visible during silence or pause
            let barHeight = max(capHeight, level * (height - capHeight * 2))
            _ = context.fillRect!(x, height - barHeight, barWidth, barHeight)

            peaks[index] = max(level, peaks[index] - Self.capFallPerFrame)
            let capY = height - max(capHeight, peaks[index] * (height - capHeight * 2)) - capHeight * 1.5
            _ = context.fillRect!(x, max(0, capY), barWidth, capHeight)
        }
    }
}
