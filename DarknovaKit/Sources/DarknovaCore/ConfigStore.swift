import Foundation

public final class ConfigStore {
    /// Settings folder names used by earlier releases, newest first.
    static let legacyFolderNames = ["Tako", "OpenKraken"]

    private let configURL: URL

    public init(configURL: URL? = nil) {
        if let configURL {
            self.configURL = configURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
            let dir = appSupport.appendingPathComponent("Darknova", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appendingPathComponent("config.json")
            ConfigStore.migrateLegacyConfig(to: url, appSupport: appSupport)
            self.configURL = url
        }
    }

    /// First start after a rename: if there is no settings file yet, copy (never move)
    /// the first legacy settings file that exists. The file holds forge tokens and the
    /// AI API key, so the original stays in place for the older app.
    static func migrateLegacyConfig(to target: URL, appSupport: URL) {
        let fm = FileManager.default
        guard !fm.fileExists(atPath: target.path) else { return }
        for folder in legacyFolderNames {
            let source = appSupport
                .appendingPathComponent(folder, isDirectory: true)
                .appendingPathComponent("config.json")
            guard fm.fileExists(atPath: source.path) else { continue }
            do {
                try fm.copyItem(at: source, to: target)
                return
            } catch {
                continue
            }
        }
    }

    public func load() -> AppConfig {
        guard let data = try? Data(contentsOf: configURL),
              let decoded = try? JSONDecoder().decode(AppConfig.self, from: data) else {
            return .default
        }
        return decoded
    }

    public func save(_ config: AppConfig) throws {
        let dir = configURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(config)
        try data.write(to: configURL, options: .atomic)
    }

    public static func importAvatarPhoto(fileURL: URL) throws -> String {
        let data = try Data(contentsOf: fileURL)
        guard data.count <= 5 * 1024 * 1024 else {
            throw GitError.commandFailed("Image file exceeds 5 MB limit")
        }
        let ext = fileURL.pathExtension.lowercased()
        let mime: String
        switch ext {
        case "png": mime = "image/png"
        case "jpg", "jpeg": mime = "image/jpeg"
        case "webp": mime = "image/webp"
        case "gif": mime = "image/gif"
        case "svg": mime = "image/svg+xml"
        default: throw GitError.commandFailed("Unsupported image format (use PNG, JPG, WebP, GIF, or SVG)")
        }
        return "data:\(mime);base64,\(data.base64EncodedString())"
    }
}
