import Darwin
import Foundation

/// The LAN listener: a forward proxy other devices on the network point at, so they open a shared site at
/// the address this Mac uses for it (`https://blog.test`). It is never an open proxy. It dials no network
/// host: a request for a `.test` name on the HTTP or HTTPS port is copied to one of two owner-only Unix
/// sockets, on which Caddy serves only the sites the owner chose. Everything else is refused.
///
/// It also serves the few files a device needs to set itself up (`LANFiles`), from one folder.
/// Runs as its own process (`paddockd lan-proxy …`) so a fault in it never takes the daemon down.
public final class LANProxy: @unchecked Sendable {
    public struct Configuration: Equatable, Sendable {
        /// The port bound on every interface.
        public var port: Int
        /// The suffix every proxied host must carry, without the dot: `test`.
        public var tld: String
        /// The ports sites use on this Mac; a request for any other port is refused.
        public var httpPort: Int
        public var httpsPort: Int
        /// Where Caddy serves the shared sites: plain HTTP, and HTTPS.
        public var httpSocket: String
        public var httpsSocket: String
        /// The folder of setup files (`index.html`, `proxy.pac`, the root certificate).
        public var files: URL

        public init(port: Int, tld: String, httpPort: Int, httpsPort: Int,
                    httpSocket: String, httpsSocket: String, files: URL) {
            self.port = port
            self.tld = tld
            self.httpPort = httpPort
            self.httpsPort = httpsPort
            self.httpSocket = httpSocket
            self.httpsSocket = httpsSocket
            self.files = files
        }

        /// The arguments after `lan-proxy`, in the order `init(arguments:)` reads them.
        public var arguments: [String] {
            ["\(port)", tld, "\(httpPort)", "\(httpsPort)", httpSocket, httpsSocket, files.path]
        }

        public init?(arguments: [String]) {
            guard arguments.count == 7,
                  let port = Int(arguments[0]), LAN.isUsablePort(port),
                  LANProxy.isHostName(arguments[1]), !arguments[1].isEmpty,
                  let httpPort = Int(arguments[2]), (1...65535).contains(httpPort),
                  let httpsPort = Int(arguments[3]), (1...65535).contains(httpsPort),
                  Wire.socketAddress(arguments[4]) != nil, Wire.socketAddress(arguments[5]) != nil else { return nil }
            self.init(port: port, tld: arguments[1].lowercased(), httpPort: httpPort, httpsPort: httpsPort,
                      httpSocket: arguments[4], httpsSocket: arguments[5],
                      files: URL(fileURLWithPath: arguments[6], isDirectory: true))
        }
    }

    /// The program that runs the listener, and the first argument that makes it do so.
    public static let executableName = "paddockd"
    public static let command = "lan-proxy"

    /// The token setup files carry where the proxy's own address belongs; replaced per request with the
    /// host and port the device used to reach it.
    public static let selfToken = "{{PADDOCK_LAN}}"
    /// A request head larger than this is refused.
    static let maxHead = 16 * 1024
    /// How long a device has to send its whole request head.
    static let headTimeout: Int = 30
    /// Connections served at once; one more is closed at once.
    static let maxConnections = 512
    /// Connections one address may hold, so one device cannot take every slot.
    static let maxConnectionsPerPeer = 96
    /// A tunnel with no byte either way for this long is closed (an idle websocket pings well inside it).
    static let idleTimeout: TimeInterval = 15 * 60
    /// After one side has finished sending, how long the other may stay silent before the tunnel closes.
    static let halfClosedTimeout: TimeInterval = 30
    /// How long one write to a peer that has stopped reading may block.
    static let sendTimeout: Int = 60
    /// How often a quiet tunnel checks whether it has been idle too long.
    static let idleCheck: Int = 20

    private let configuration: Configuration
    private let log: @Sendable (String) -> Void
    private let lock = NSLock()
    private var connections = 0
    private var connectionsByPeer: [String: Int] = [:]

    public init(configuration: Configuration,
                log: @escaping @Sendable (String) -> Void = { fputs("\($0)\n", stderr) }) {
        self.configuration = configuration
        self.log = log
    }

    // MARK: Listening

    public enum ListenError: Error, CustomStringConvertible {
        case cannotListen(String)
        public var description: String {
            switch self { case .cannotListen(let what): return what }
        }
    }

    /// Binds every interface (IPv4 and IPv6) and serves until the process ends.
    public func run() throws -> Never {
        let listeners = try [listen(family: AF_INET), listen(family: AF_INET6)]
        log("paddock lan: listening on port \(configuration.port)")
        for fd in listeners.dropFirst() {
            let thread = Thread { [self] in acceptLoop(fd) }
            thread.name = "app.paddock.lan-accept"
            thread.start()
        }
        acceptLoop(listeners[0])
    }

    private func listen(family: Int32) throws -> Int32 {
        let fd = socket(family, SOCK_STREAM, 0)
        guard fd >= 0 else { throw ListenError.cannotListen("cannot create a socket: \(String(cString: strerror(errno)))") }
        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
        let bound: Int32
        if family == AF_INET6 {
            setsockopt(fd, IPPROTO_IPV6, IPV6_V6ONLY, &yes, socklen_t(MemoryLayout<Int32>.size))
            var address = sockaddr_in6()
            address.sin6_len = UInt8(MemoryLayout<sockaddr_in6>.size)
            address.sin6_family = sa_family_t(AF_INET6)
            address.sin6_port = in_port_t(configuration.port).bigEndian
            address.sin6_addr = in6addr_any
            bound = withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in6>.size))
                }
            }
        } else {
            var address = sockaddr_in()
            address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            address.sin_family = sa_family_t(AF_INET)
            address.sin_port = in_port_t(configuration.port).bigEndian
            address.sin_addr = in_addr(s_addr: INADDR_ANY)
            bound = withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }
        guard bound == 0, Darwin.listen(fd, 128) == 0 else {
            let reason = String(cString: strerror(errno))
            close(fd)
            throw ListenError.cannotListen("cannot listen on all interfaces, port \(configuration.port): \(reason)")
        }
        return fd
    }

    private func acceptLoop(_ listener: Int32) -> Never {
        while true {
            var storage = sockaddr_storage()
            var length = socklen_t(MemoryLayout<sockaddr_storage>.size)
            let fd = withUnsafeMutablePointer(to: &storage) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { accept(listener, $0, &length) }
            }
            guard fd >= 0 else {
                if errno != EINTR && errno != ECONNABORTED { Thread.sleep(forTimeInterval: 0.05) }
                continue
            }
            let peer = Self.describe(storage)
            lock.lock()
            let admitted = connections < Self.maxConnections
                && connectionsByPeer[peer, default: 0] < Self.maxConnectionsPerPeer
            if admitted {
                connections += 1
                connectionsByPeer[peer, default: 0] += 1
            }
            lock.unlock()
            guard admitted else { close(fd); continue }
            var yes: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))
            setsockopt(fd, SOL_SOCKET, SO_KEEPALIVE, &yes, socklen_t(MemoryLayout<Int32>.size))
            setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &yes, socklen_t(MemoryLayout<Int32>.size))
            Self.setSendTimeout(fd, seconds: Self.sendTimeout)
            let thread = Thread { [self] in
                serve(fd, peer: peer)
                lock.lock()
                connections -= 1
                if let held = connectionsByPeer[peer], held > 1 {
                    connectionsByPeer[peer] = held - 1
                } else {
                    connectionsByPeer[peer] = nil
                }
                lock.unlock()
            }
            thread.stackSize = 256 * 1024
            thread.start()
        }
    }

    // MARK: One connection

    private func serve(_ client: Int32, peer: String) {
        guard let (head, rest) = Self.readHead(client, within: TimeInterval(Self.headTimeout)) else {
            close(client)
            return
        }
        guard let request = Request(head: head) else {
            respond(client, status: "400 Bad Request", text: "Paddock didn't understand that request.\n")
            return
        }
        let files = configuration.files
        let decision = Self.route(request, configuration: configuration) { host, port in
            LANDevServers.load(from: files).allows(host: host, port: port)
        }
        switch decision {
        case .dial(let port):
            guard let upstream = LANDevServers.connectLoopback(port: port) else {
                log("\(peer) \(request.method) \(request.target) 502")
                respond(client, status: "502 Bad Gateway", text: "The site's dev server isn't running.\n")
                return
            }
            log("\(peer) CONNECT \(request.target) dev server")
            guard Self.writeAll(client, Array("HTTP/1.1 200 Connection Established\r\n\r\n".utf8)),
                  rest.isEmpty || Self.writeAll(upstream, rest) else {
                close(client); close(upstream)
                return
            }
            Self.relay(client, upstream)
        case .tunnel(let socketPath):
            guard let upstream = Self.connectUnix(socketPath) else {
                log("\(peer) \(request.method) \(request.target) 502")
                respond(client, status: "502 Bad Gateway", text: "Paddock isn't serving sites right now.\n")
                return
            }
            log("\(peer) CONNECT \(request.target)")
            guard Self.writeAll(client, Array("HTTP/1.1 200 Connection Established\r\n\r\n".utf8)),
                  rest.isEmpty || Self.writeAll(upstream, rest) else {
                close(client); close(upstream)
                return
            }
            Self.relay(client, upstream)
        case .forward(let socketPath, let rewritten):
            guard let upstream = Self.connectUnix(socketPath) else {
                log("\(peer) \(request.method) \(request.target) 502")
                respond(client, status: "502 Bad Gateway", text: "Paddock isn't serving sites right now.\n")
                return
            }
            log("\(peer) \(request.method) \(request.target)")
            guard Self.writeAll(upstream, rewritten + rest) else {
                close(client); close(upstream)
                return
            }
            Self.relay(client, upstream)
        case .file(let name):
            serveFile(client, name: name, request: request, peer: peer)
        case .refused(let status, let text):
            log("\(peer) \(request.method) \(request.target) \(status.prefix(3))")
            respond(client, status: status, text: text)
        }
    }

    private func serveFile(_ client: Int32, name: String, request: Request, peer: String) {
        let url = configuration.files.appendingPathComponent(name)
        guard var body = try? Data(contentsOf: url) else {
            log("\(peer) \(request.method) \(request.target) 404")
            respond(client, status: "404 Not Found", text: "Not found.\n")
            return
        }
        let type = Self.contentType(name)
        if type.hasPrefix("text/") || type.hasPrefix("application/x-ns-proxy-autoconfig") {
            let own = request.ownAddress(fallbackPort: configuration.port)
            body = Data(String(decoding: body, as: UTF8.self)
                .replacingOccurrences(of: Self.selfToken, with: own).utf8)
        }
        log("\(peer) \(request.method) \(request.target) 200")
        let header = "HTTP/1.1 200 OK\r\nContent-Type: \(type)\r\nContent-Length: \(body.count)\r\n"
            + "Cache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nConnection: close\r\n\r\n"
        _ = Self.writeAll(client, Array(header.utf8) + (request.method == "HEAD" ? [] : Array(body)))
        Self.finish(client)
    }

    private func respond(_ client: Int32, status: String, text: String) {
        let body = Array(text.utf8)
        let header = "HTTP/1.1 \(status)\r\nContent-Type: text/plain; charset=utf-8\r\n"
            + "Content-Length: \(body.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
        _ = Self.writeAll(client, Array(header.utf8) + body)
        Self.finish(client)
    }

    // MARK: Deciding (pure, tested directly)

    struct Request: Equatable {
        var method: String
        var target: String
        /// Header lines after the request line, as sent.
        var headers: [String]

        init?(head: [UInt8]) {
            // ISO Latin-1 keeps every byte as it was, so a rewritten head is the bytes the device sent.
            guard let text = String(bytes: head, encoding: .isoLatin1) else { return nil }
            var lines = text.components(separatedBy: "\r\n")
            while lines.last?.isEmpty == true { lines.removeLast() }
            guard let first = lines.first else { return nil }
            let parts = first.split(separator: " ", omittingEmptySubsequences: true)
            guard parts.count == 3, parts[2].hasPrefix("HTTP/1.") else { return nil }
            method = String(parts[0])
            target = String(parts[1])
            headers = Array(lines.dropFirst())
        }

        func header(_ name: String) -> String? {
            let prefix = name.lowercased() + ":"
            return headers.first { $0.lowercased().hasPrefix(prefix) }
                .map { String($0.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces) }
        }

        /// The host and port the device used to reach the proxy, for links back to it; only a plain
        /// host name or address with an optional port is echoed.
        func ownAddress(fallbackPort: Int) -> String {
            if let host = header("Host"), !host.isEmpty, host.count <= 255,
               host.unicodeScalars.allSatisfy({ LANProxy.addressScalars.contains($0) }) {
                return host
            }
            return "localhost:\(fallbackPort)"
        }
    }

    enum Route: Equatable {
        /// Answer 200, then copy bytes both ways with this Unix socket.
        case tunnel(String)
        /// Answer 200, then copy bytes both ways with the shared site's dev server on this loopback port.
        case dial(Int)
        /// Send these bytes (the request head in origin form) to this Unix socket, then copy both ways.
        case forward(String, [UInt8])
        /// One of the setup files.
        case file(String)
        case refused(status: String, text: String)
    }

    static let notShared = "This proxy only opens the sites shared from Paddock.\n"
    static let addressScalars = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-:[]")

    /// `devServer` answers whether a shared site's dev server is announced at that host and port now.
    static func route(_ request: Request, configuration: Configuration,
                      devServer: (String, Int) -> Bool = { _, _ in false }) -> Route {
        let refused = Route.refused(status: "403 Forbidden", text: notShared)
        if request.method == "CONNECT" {
            guard let (host, port) = hostAndPort(request.target, defaultPort: nil),
                  isShareable(host, tld: configuration.tld) else { return refused }
            if port == configuration.httpsPort { return .tunnel(configuration.httpsSocket) }
            if port == configuration.httpPort { return .tunnel(configuration.httpSocket) }
            if port != configuration.port, devServer(host, port) { return .dial(port) }
            return refused
        }
        let lowered = request.target.lowercased()
        if lowered.hasPrefix("http://") {
            let afterScheme = request.target.dropFirst("http://".count)
            let authority = afterScheme.prefix { $0 != "/" && $0 != "?" && $0 != "#" }
            var path = String(afterScheme.dropFirst(authority.count))
            if !path.hasPrefix("/") { path = "/" + path }
            guard !authority.contains("@"),
                  let (host, port) = hostAndPort(String(authority), defaultPort: 80),
                  isShareable(host, tld: configuration.tld), port == configuration.httpPort else { return refused }
            // Origin form, one request per connection: a second request on it would arrive in proxy form
            // again, which only this code understands.
            let dropped = ["proxy-connection:", "proxy-authorization:", "connection:", "keep-alive:"]
            let kept = request.headers.filter { line in !dropped.contains { line.lowercased().hasPrefix($0) } }
            let head = (["\(request.method) \(path) HTTP/1.1"] + kept + ["Connection: close", "", ""])
                .joined(separator: "\r\n")
            guard let bytes = head.data(using: .isoLatin1) else { return refused }
            return .forward(configuration.httpSocket, Array(bytes))
        }
        guard !lowered.contains("://") else { return refused }
        guard request.method == "GET" || request.method == "HEAD" else {
            return .refused(status: "405 Method Not Allowed", text: "Not allowed.\n")
        }
        let path = request.target.prefix { $0 != "?" && $0 != "#" }
        if path == "/" { return .file(LANFiles.setupPage) }
        let name = String(path.dropFirst())
        guard path.hasPrefix("/"), LANFiles.served.contains(name) else {
            return .refused(status: "404 Not Found", text: "Not found.\n")
        }
        return .file(name)
    }

    /// `host:port`. A bracketed IPv6 literal or anything that is not a host name is nil: no site has one.
    static func hostAndPort(_ authority: String, defaultPort: Int?) -> (String, Int)? {
        let parts = authority.split(separator: ":", omittingEmptySubsequences: false)
        switch parts.count {
        case 1:
            guard let defaultPort, isHostName(authority) else { return nil }
            return (authority.lowercased(), defaultPort)
        case 2:
            guard let port = Int(parts[1]), (1...65535).contains(port), parts[1].allSatisfy(\.isNumber),
                  isHostName(String(parts[0])) else { return nil }
            return (parts[0].lowercased(), port)
        default:
            return nil
        }
    }

    static func isHostName(_ text: String) -> Bool {
        !text.isEmpty && text.utf8.count <= 253 && !text.hasPrefix(".") && !text.hasPrefix("-")
            && text.unicodeScalars.allSatisfy { scalar in
                (scalar.value >= 0x61 && scalar.value <= 0x7A) || (scalar.value >= 0x41 && scalar.value <= 0x5A)
                    || (scalar.value >= 0x30 && scalar.value <= 0x39) || scalar == "." || scalar == "-"
            }
    }

    /// A name under the sites' suffix (`blog.test`, `api.blog.test`). Which of those are shared is
    /// Caddy's answer on the socket, not decided here.
    static func isShareable(_ host: String, tld: String) -> Bool {
        var name = host.lowercased()
        if name.hasSuffix(".") { name.removeLast() }
        return name.hasSuffix("." + tld.lowercased()) && name.count > tld.count + 1
    }

    static func contentType(_ name: String) -> String {
        switch (name as NSString).pathExtension.lowercased() {
        case "html": return "text/html; charset=utf-8"
        case "pac": return "application/x-ns-proxy-autoconfig"
        case "crt": return "application/x-x509-ca-cert"
        default: return "application/octet-stream"
        }
    }

    // MARK: Bytes

    /// Reads up to the blank line that ends a request head. Returns the head (through the blank line)
    /// and whatever followed it in the same reads; nil when the device sent no complete head.
    /// The whole head must arrive within `seconds`, however it is split into packets.
    static func readHead(_ fd: Int32, within seconds: TimeInterval) -> (head: [UInt8], rest: [UInt8])? {
        var buffer: [UInt8] = []
        var chunk = [UInt8](repeating: 0, count: 4096)
        let terminator: [UInt8] = [13, 10, 13, 10]
        let deadline = Date().addingTimeInterval(seconds)
        while buffer.count <= maxHead {
            let left = deadline.timeIntervalSinceNow
            guard left > 0 else { return nil }
            setReceiveTimeout(fd, seconds: max(1, Int(left.rounded(.up))))
            let n = chunk.withUnsafeMutableBytes { recv(fd, $0.baseAddress, $0.count, 0) }
            if n < 0 && errno == EINTR { continue }
            guard n > 0 else { return nil }
            let searchFrom = max(0, buffer.count - 3)
            buffer.append(contentsOf: chunk[0..<n])
            if let end = firstRange(of: terminator, in: buffer, from: searchFrom) {
                let headEnd = end + terminator.count
                guard headEnd <= maxHead else { return nil }
                return (Array(buffer[0..<headEnd]), Array(buffer[headEnd...]))
            }
        }
        return nil
    }

    static func firstRange(of needle: [UInt8], in haystack: [UInt8], from start: Int) -> Int? {
        guard haystack.count >= needle.count else { return nil }
        var i = start
        while i <= haystack.count - needle.count {
            if haystack[i] == needle[0], Array(haystack[i..<(i + needle.count)]) == needle { return i }
            i += 1
        }
        return nil
    }

    static func writeAll(_ fd: Int32, _ bytes: [UInt8]) -> Bool {
        var sent = 0
        while sent < bytes.count {
            let n = bytes.withUnsafeBytes { send(fd, $0.baseAddress! + sent, bytes.count - sent, 0) }
            if n < 0 && errno == EINTR { continue }
            guard n > 0 else { return false }
            sent += n
        }
        return true
    }

    /// Sends what is queued, then closes: the device reads the whole answer before the connection ends.
    static func finish(_ fd: Int32) {
        shutdown(fd, SHUT_WR)
        setReceiveTimeout(fd, seconds: 1)
        var sink = [UInt8](repeating: 0, count: 1024)
        var drained = 0
        let deadline = Date().addingTimeInterval(2)
        while drained < 64 * 1024, Date() < deadline {
            let n = sink.withUnsafeMutableBytes { recv(fd, $0.baseAddress, $0.count, 0) }
            guard n > 0 else { break }
            drained += n
        }
        close(fd)
    }

    static func setSendTimeout(_ fd: Int32, seconds: Int) {
        var timeout = timeval(tv_sec: seconds, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
    }

    static func setReceiveTimeout(_ fd: Int32, seconds: Int) {
        var timeout = timeval(tv_sec: seconds, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
    }

    static func connectUnix(_ path: String) -> Int32? {
        guard var address = Wire.socketAddress(path) else { return nil }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))
        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard connected == 0 else {
            close(fd)
            return nil
        }
        return fd
    }

    /// What the two directions of one tunnel share: when a byte last moved, and whether a side has finished.
    private final class TunnelState: @unchecked Sendable {
        private let lock = NSLock()
        private var lastActivity = Date()
        private var oneSideFinished = false

        func moved() {
            lock.lock()
            lastActivity = Date()
            lock.unlock()
        }

        func finished() {
            lock.lock()
            oneSideFinished = true
            lastActivity = Date()
            lock.unlock()
        }

        /// Whether the tunnel has been quiet longer than it may be.
        var expired: Bool {
            lock.lock()
            defer { lock.unlock() }
            let limit = oneSideFinished ? LANProxy.halfClosedTimeout : LANProxy.idleTimeout
            return Date().timeIntervalSince(lastActivity) > limit
        }
    }

    /// Copies bytes both ways until both directions have ended, then closes both. One thread per
    /// direction, so a full buffer one way never stalls the other. A tunnel that goes quiet both ways for
    /// `idleTimeout`, or stays half-closed for `halfClosedTimeout`, is closed: a device cannot hold a
    /// connection for ever by doing nothing.
    static func relay(_ a: Int32, _ b: Int32) {
        let state = TunnelState()
        for fd in [a, b] {
            setReceiveTimeout(fd, seconds: idleCheck)
            setSendTimeout(fd, seconds: sendTimeout)
        }
        let done = DispatchSemaphore(value: 0)
        let back = Thread {
            pump(from: b, to: a, state: state)
            done.signal()
        }
        back.stackSize = 256 * 1024
        back.start()
        pump(from: a, to: b, state: state)
        done.wait()
        close(a)
        close(b)
    }

    private static func pump(from source: Int32, to destination: Int32, state: TunnelState) {
        var buffer = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            let n = buffer.withUnsafeMutableBytes { recv(source, $0.baseAddress, $0.count, 0) }
            if n < 0 && errno == EINTR { continue }
            if n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK) {
                // Nothing arrived this way for a while; the tunnel lives on while the other way is busy.
                if state.expired { break }
                continue
            }
            if n == 0 {
                // The sender finished: pass that on, and let the other direction finish by itself.
                state.finished()
                shutdown(destination, SHUT_WR)
                return
            }
            guard n > 0 else { break }
            state.moved()
            var sent = 0
            var failed = false
            while sent < n {
                let m = buffer.withUnsafeBytes { send(destination, $0.baseAddress! + sent, n - sent, 0) }
                if m < 0 && errno == EINTR { continue }
                guard m > 0 else { failed = true; break }
                sent += m
            }
            if failed { break }
        }
        // An error, a stalled peer or a timeout either way ends both directions.
        shutdown(source, SHUT_RDWR)
        shutdown(destination, SHUT_RDWR)
    }

    private static func describe(_ storage: sockaddr_storage) -> String {
        var storage = storage
        var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        let length = socklen_t(storage.ss_len)
        let result = withUnsafePointer(to: &storage) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                getnameinfo($0, length, &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST)
            }
        }
        return result == 0 ? String(cString: host) : "?"
    }
}
