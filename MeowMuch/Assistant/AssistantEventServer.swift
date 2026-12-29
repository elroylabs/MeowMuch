import Foundation

/// Receives hook messages from an AI coding tool over a socket: a private file on this Mac
/// that programs can talk through. Nothing is saved, and nothing goes over the network.
final class AssistantEventServer {
    static func socketPath(for provider: AssistantProvider) -> String {
        URL.applicationSupportDirectory
            .appending(path: "MeowMuch/\(provider.socketName)").path(percentEncoded: false)
    }

    private let path: String
    private let onEvent: @MainActor (AssistantEvent) -> Void
    /// One message at a time, so events stay in order.
    private let queue = DispatchQueue(label: "MeowMuch.assistant-events")
    private var source: DispatchSourceRead?

    /// Far bigger than any normal message. Stops a runaway one from filling memory.
    private static let maxMessageSize = 64 * 1024 * 1024

    init(path: String, onEvent: @escaping @MainActor (AssistantEvent) -> Void) {
        self.path = path
        self.onEvent = onEvent
    }

    /// Returns false if the socket couldn't be opened.
    @discardableResult
    func start() -> Bool {
        guard source == nil else { return true }

        // Only this user may open the folder, and so the socket.
        let folder = (path as NSString).deletingLastPathComponent
        try? FileManager.default.createDirectory(
            atPath: folder, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])

        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let capacity = MemoryLayout.size(ofValue: address.sun_path)
        guard path.utf8.count < capacity else { return false }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: path.utf8) }

        let listener = socket(AF_UNIX, SOCK_STREAM, 0)
        guard listener >= 0 else { return false }
        unlink(path)  // left over from last time
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(listener, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard bound == 0, chmod(path, 0o600) == 0, listen(listener, 64) == 0 else {
            close(listener)
            return false
        }

        let source = DispatchSource.makeReadSource(fileDescriptor: listener, queue: queue)
        let onEvent = onEvent
        source.setEventHandler {
            guard let event = Self.receive(from: listener) else { return }
            DispatchQueue.main.async { MainActor.assumeIsolated { onEvent(event) } }
        }
        source.setCancelHandler { close(listener) }
        source.resume()
        self.source = source
        return true
    }

    func stop() {
        source?.cancel()
        source = nil
    }

    private static func receive(from listener: Int32) -> AssistantEvent? {
        let connection = accept(listener, nil, nil)
        guard connection >= 0 else { return nil }
        defer { close(connection) }

        // Don't let a stuck sender hold up the ones after it.
        var timeout = timeval(tv_sec: 1, tv_usec: 0)
        setsockopt(connection, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))

        var message = Data()
        var buffer = [UInt8](repeating: 0, count: 64 * 1024)
        while message.count < maxMessageSize {
            let count = read(connection, &buffer, buffer.count)
            guard count > 0 else { break }
            message.append(contentsOf: buffer[0..<count])
            // Stop once the message is whole. Waiting for the sender to hang up can take
            // the full timeout after a large message, and the assistant would be waiting too.
            if endsLikeJSON(message),
               (try? JSONSerialization.jsonObject(with: message)) != nil {
                break
            }
        }
        return AssistantEvent(json: message)
    }

    /// A cheap check, so the real one doesn't run on every piece of a long message.
    private static func endsLikeJSON(_ data: Data) -> Bool {
        let whitespace = Set("\n\r\t ".utf8)
        return data.last { !whitespace.contains($0) } == UInt8(ascii: "}")
    }
}
