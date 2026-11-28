import Darwin
import Foundation

/// The dev servers of shared sites, as the LAN listener may reach them. A site that runs one (Vite, through
/// Laravel's plugin) says where in its `public/hot` file: `https://blog.test:5173`. While that file names
/// the site's own host and a port, a device may open exactly that host and port, so the page's scripts and
/// hot reload load there as they do on this Mac. Nothing else on loopback is reachable this way.
public struct LANDevServers: Equatable, Sendable {
    /// The file the daemon writes beside the setup files. Never served to a device.
    public static let fileName = "devservers.tsv"
    /// Where Laravel's Vite plugin records a running dev server, inside the site's folder.
    static let hotFile = "public/hot"
    /// A hot file is one short address.
    static let maxHotBytes = 2048

    /// Shared sites: host (`blog.test`) and folder.
    public var sites: [String: String]
    /// Ports no dev server may claim: Paddock's own and its services'.
    public var reserved: Set<Int>

    public init(sites: [String: String] = [:], reserved: Set<Int> = []) {
        self.sites = sites
        self.reserved = reserved
    }

    public var text: String {
        let siteLines = sites.sorted { $0.key < $1.key }.map { "site\t\($0.key)\t\($0.value)" }
        let reservedLines = reserved.sorted().map { "reserved\t\($0)" }
        return (siteLines + reservedLines).joined(separator: "\n") + "\n"
    }

    public init(text: String) {
        self.init()
        for line in text.split(separator: "\n") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            if fields.count == 3, fields[0] == "site" { sites[fields[1].lowercased()] = fields[2] }
            if fields.count == 2, fields[0] == "reserved", let port = Int(fields[1]) { reserved.insert(port) }
        }
    }

    public static func load(from folder: URL) -> LANDevServers {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(fileName)) else { return LANDevServers() }
        return LANDevServers(text: String(decoding: data, as: UTF8.self))
    }

    /// Whether a device may open `host:port`: `host` is a shared site (or a name under it) whose hot
    /// file, read now, names that very host and port, and the program listening on that port was started
    /// in that site's folder. The last part is what a hot file cannot fake: one left behind by a dev
    /// server that crashed, or naming a port some other program holds (another project, a database), opens
    /// nothing.
    public func allows(host: String, port: Int,
                       readHot: (String) -> String? = LANDevServers.readHot,
                       listenerFolders: (Int) -> [String] = LANDevServers.listenerFolders) -> Bool {
        guard (1024...65535).contains(port), !reserved.contains(port) else { return false }
        let name = host.lowercased()
        guard let folder = sites.first(where: { name == $0.key || name.hasSuffix("." + $0.key) })?.value,
              let hot = readHot(folder), let announced = Self.endpoint(inHot: hot),
              announced.host == name, announced.port == port else { return false }
        let site = Self.resolved(folder)
        let listeners = listenerFolders(port).map(Self.resolved)
        return !listeners.isEmpty && listeners.allSatisfy { $0 == site || $0.hasPrefix(site + "/") }
    }

    static func resolved(_ path: String) -> String {
        URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL.path
    }

    /// The working folders of the programs listening on a loopback TCP port; empty when none does, or when
    /// one is not this user's to look at.
    public static func listenerFolders(port: Int) -> [String] {
        let holders = PortCheck.lsofListeners(port: port)
        var folders: [String] = []
        for holder in holders {
            guard holder.ownedByCurrentUser, let pid = holder.pid, let folder = workingFolder(pid: pid) else { return [] }
            folders.append(folder)
        }
        return folders
    }

    static func workingFolder(pid: Int32) -> String? {
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }
        return withUnsafePointer(to: &info.pvi_cdir.vip_path) {
            $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) { String(cString: $0) }
        }
    }

    /// The host and port a hot file announces; nil unless it is one http(s) address with an explicit port.
    static func endpoint(inHot text: String) -> (host: String, port: Int)? {
        let line = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty, !line.contains(where: \.isWhitespace),
              let url = URLComponents(string: line),
              url.scheme == "https" || url.scheme == "http",
              url.user == nil, url.password == nil,
              let host = url.host?.lowercased(), LANProxy.isHostName(host),
              let port = url.port else { return nil }
        return (host, port)
    }

    public static func readHot(siteFolder: String) -> String? {
        let url = URL(fileURLWithPath: siteFolder, isDirectory: true).appendingPathComponent(hotFile)
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        let data = handle.readData(ofLength: maxHotBytes + 1)
        guard data.count <= maxHotBytes else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Connects to the dev server on this Mac's loopback (IPv4, then IPv6); nil when nothing listens.
    static func connectLoopback(port: Int) -> Int32? {
        var yes: Int32 = 1
        let v4 = socket(AF_INET, SOCK_STREAM, 0)
        if v4 >= 0 {
            setsockopt(v4, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))
            var address = sockaddr_in()
            address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            address.sin_family = sa_family_t(AF_INET)
            address.sin_port = in_port_t(port).bigEndian
            address.sin_addr = in_addr(s_addr: INADDR_LOOPBACK.bigEndian)
            let connected = withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.connect(v4, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            if connected == 0 { return v4 }
            close(v4)
        }
        let v6 = socket(AF_INET6, SOCK_STREAM, 0)
        guard v6 >= 0 else { return nil }
        setsockopt(v6, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))
        var address = sockaddr_in6()
        address.sin6_len = UInt8(MemoryLayout<sockaddr_in6>.size)
        address.sin6_family = sa_family_t(AF_INET6)
        address.sin6_port = in_port_t(port).bigEndian
        address.sin6_addr = in6addr_loopback
        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(v6, $0, socklen_t(MemoryLayout<sockaddr_in6>.size))
            }
        }
        guard connected == 0 else {
            close(v6)
            return nil
        }
        return v6
    }
}

/// Gives a site's dev server the site's own certificate, the way Laravel's Vite plugin already looks for
/// one: a Valet-style folder holding `config.json` (the suffix) and `Certificates/<host>.crt` and `.key`.
/// With it `vite` serves `https://<site>.test:<port>` with no change to the project, and a device that
/// trusts Paddock's root trusts the dev server too. The entries are links to the certificate Caddy keeps
/// renewed, so they are always the current one.
public enum DevServerCertificates {
    /// Marks a folder as made by Paddock. One made by Valet itself is never touched.
    static let marker = ".paddock"

    /// `~/.config/valet` on the real system (where the plugin looks); inside the home for any other.
    public static func folder(paths: Paths) -> URL {
        paths.isSystemHome
            ? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/valet", isDirectory: true)
            : paths.home.appendingPathComponent("valet-compat", isDirectory: true)
    }

    /// What Paddock writes as the folder's `config.json`; any other content means the folder is in use
    /// by something else.
    static func configData(tld: String) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["tld": tld], options: [.sortedKeys])
    }

    /// Makes the folder name exactly `hosts`; with none, takes Paddock's own entries away. Returns false,
    /// changing nothing, when the folder is not Paddock's to manage: it exists without the marker, it or
    /// its `Certificates` is a link, or its `config.json` is not the one Paddock wrote (Valet was installed
    /// into it since). Paddock only ever removes what it made: links that point into `issued`, its marker,
    /// its own `config.json`, and a folder left empty.
    @discardableResult
    public static func sync(hosts: [String], tld: String, issued: URL, folder: URL) throws -> Bool {
        let fm = FileManager.default
        let certificates = folder.appendingPathComponent("Certificates", isDirectory: true)
        let markerFile = folder.appendingPathComponent(marker)
        let configFile = folder.appendingPathComponent("config.json")
        let ours = try configData(tld: tld)
        let exists = isPresent(folder.path)
        if exists {
            guard !isLink(folder.path), !isLink(certificates.path), fm.fileExists(atPath: markerFile.path) else { return false }
            if let current = try? Data(contentsOf: configFile), !isPaddockConfig(current) { return false }
        }
        let names = hosts.filter(LANProxy.isHostName)
        let issuedPrefix = issued.standardizedFileURL.path + "/"
        var wanted: [String: String] = [:]
        for host in names {
            let source = issued.appendingPathComponent(host, isDirectory: true)
            wanted["\(host).crt"] = source.appendingPathComponent("\(host).crt").path
            wanted["\(host).key"] = source.appendingPathComponent("\(host).key").path
        }
        // Stale entries: only links Paddock made (they point into Caddy's storage) are ever removed.
        for entry in (try? fm.contentsOfDirectory(atPath: certificates.path)) ?? [] {
            let path = certificates.appendingPathComponent(entry).path
            guard let target = try? fm.destinationOfSymbolicLink(atPath: path),
                  target.hasPrefix(issuedPrefix), wanted[entry] != target else { continue }
            try fm.removeItem(atPath: path)
        }
        guard !names.isEmpty else {
            guard exists else { return true }
            if let current = try? Data(contentsOf: configFile), isPaddockConfig(current) { try? fm.removeItem(at: configFile) }
            try? fm.removeItem(at: markerFile)
            // rmdir, not a recursive delete: anything Paddock did not make keeps the folder.
            rmdir(certificates.path)
            rmdir(folder.path)
            return true
        }
        try fm.createDirectory(at: certificates, withIntermediateDirectories: true)
        try Data().write(to: markerFile)
        try ours.write(to: configFile, options: .atomic)
        for (entry, target) in wanted {
            let path = certificates.appendingPathComponent(entry).path
            // A file someone else put under that name is left as it is.
            if !isPresent(path) { try fm.createSymbolicLink(atPath: path, withDestinationPath: target) }
        }
        return true
    }

    /// Exactly one key, `tld`: the file as Paddock writes it.
    static func isPaddockConfig(_ data: Data) -> Bool {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        return object.count == 1 && object["tld"] is String
    }

    /// Whether anything is at `path`, a dangling link included.
    static func isPresent(_ path: String) -> Bool {
        var info = stat()
        return lstat(path, &info) == 0
    }

    static func isLink(_ path: String) -> Bool {
        var info = stat()
        return lstat(path, &info) == 0 && (info.st_mode & S_IFMT) == S_IFLNK
    }
}
