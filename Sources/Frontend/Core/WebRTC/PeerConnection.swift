import JavaScriptKit
import JavaScriptEventLoop

/// Reasons a WebRTC operation can fail.
enum WebRTCError: Error, Equatable {
    /// `RTCPeerConnection` is missing or refused the configuration
    case unsupported
    /// Invalid SDP / candidate JSON
    case invalidDescription
    /// The browser rejected the operation
    case failed(String)
}

/// A browser `RTCPeerConnection` to one remote peer.
///
/// Session descriptions and ICE candidates cross the boundary as JSON text (exactly what the
/// signaling server relays), so no JS object leaves this class.
/// Candidates that arrive before the remote description are queued and applied after it.
///
/// Event callbacks run synchronously inside the browser's event handlers, on the main thread.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
final class PeerConnection: @unchecked Sendable {
    /// A local ICE candidate to send to the peer (JSON of `RTCIceCandidate`).
    var onIceCandidate: ((String) -> Void)?
    /// A remote media stream arrived (listener side).
    var onRemoteStream: ((JSObject) -> Void)?
    /// `connectionState` changed: "new", "connecting", "connected", "disconnected", "failed" or "closed".
    var onStateChange: ((String) -> Void)?

    private let connection: JSObject
    private var listeners: [JSEventListener] = []
    private var hasRemoteDescription = false
    private var pendingCandidates: [String] = []
    private var isClosed = false

    /// - Parameter iceServersJSON: the body of `GET /api/sharing/ice-servers` (`{ "iceServers": [...] }`).
    init(iceServersJSON: String) throws(WebRTCError) {
        guard let connectionClass = JSObject.global.RTCPeerConnection.function,
            let configuration = JSObject.global.Object.function?.new()
        else { throw .unsupported }
        if let servers = Browser.parseJSON(iceServersJSON)?.object?["iceServers"].object {
            configuration["iceServers"] = .object(servers)
        }
        guard let connection = try? connectionClass.throws.new(configuration) else {
            throw .unsupported
        }
        self.connection = connection

        listeners = [
            JSEventListener(target: connection, event: "icecandidate") { [weak self] event in
                // A null candidate marks the end of gathering
                guard let candidate = event.object?["candidate"], candidate.object != nil,
                    let json = Browser.stringifyJSON(candidate)
                else { return }
                self?.onIceCandidate?(json)
            },
            JSEventListener(target: connection, event: "track") { [weak self] event in
                guard let self, let event = event.object else { return }
                if let stream = event["streams"].object?[0].object {
                    self.onRemoteStream?(stream)
                } else if let track = event["track"].object,
                    let streamClass = JSObject.global.MediaStream.function,
                    let tracks = JSObject.global.Array.function?.new()
                {
                    // Tracks added without a stream: wrap the track in one
                    _ = tracks.push!(track)
                    self.onRemoteStream?(streamClass.new(tracks))
                }
            },
            JSEventListener(target: connection, event: "connectionstatechange") { [weak self] _ in
                guard let self else { return }
                self.onStateChange?(self.connection["connectionState"].string ?? "new")
            },
        ]
    }

    /// Sends every track of `stream` to the peer (host side, before `makeOffer`).
    func addTracks(from stream: JSObject) {
        guard let tracks = stream.getTracks?().object else { return }
        let count = Int(tracks["length"].number ?? 0)
        for index in 0..<count {
            if let track = tracks[index].object {
                _ = connection.addTrack!(track, stream)
            }
        }
    }

    /// Creates an offer, sets it as the local description and returns it as JSON.
    func makeOffer() async throws(WebRTCError) -> String {
        let offer = try await Self.resolve(connection.createOffer!())
        return try await setLocalDescription(offer)
    }

    /// Creates an answer to the remote offer, sets it as the local description and returns it as JSON.
    func makeAnswer() async throws(WebRTCError) -> String {
        let answer = try await Self.resolve(connection.createAnswer!())
        return try await setLocalDescription(answer)
    }

    /// Applies the peer's offer / answer, then any queued candidates.
    func setRemoteDescription(_ json: String) async throws(WebRTCError) {
        guard let description = Browser.parseJSON(json), description.object != nil else {
            throw .invalidDescription
        }
        _ = try await Self.resolve(connection.setRemoteDescription!(description))
        hasRemoteDescription = true
        let queued = pendingCandidates
        pendingCandidates = []
        for candidate in queued {
            await addIceCandidate(candidate)
        }
    }

    /// Applies a remote ICE candidate (queued until the remote description is set).
    /// A rejected candidate is skipped: the others may still connect.
    func addIceCandidate(_ json: String) async {
        guard !isClosed else { return }
        guard hasRemoteDescription else {
            pendingCandidates.append(json)
            return
        }
        guard let candidate = Browser.parseJSON(json), candidate.object != nil else { return }
        _ = try? await Self.resolve(connection.addIceCandidate!(candidate))
    }

    /// Closes the connection and drops the callbacks. Safe to call more than once.
    func close() {
        guard !isClosed else { return }
        isClosed = true
        for listener in listeners {
            listener.remove()
        }
        listeners = []
        onIceCandidate = nil
        onRemoteStream = nil
        onStateChange = nil
        _ = connection.close!()
    }

    // MARK: - Private

    private func setLocalDescription(_ description: JSValue) async throws(WebRTCError) -> String {
        _ = try await Self.resolve(connection.setLocalDescription!(description))
        // `localDescription` may already hold candidates gathered meanwhile
        let local = connection["localDescription"]
        guard local.object != nil, let json = Browser.stringifyJSON(local) else {
            throw .invalidDescription
        }
        return json
    }

    private static func resolve(_ value: JSValue) async throws(WebRTCError) -> JSValue {
        guard let object = value.object, let promise = JSPromise(object) else {
            throw .failed("not a Promise")
        }
        do {
            return try await promise.value()
        } catch {
            throw .failed(error.errorMessage)
        }
    }
}
