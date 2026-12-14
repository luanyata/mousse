//
//  MousseBackendConfiguration.swift
//  mousse Watch App
//
//  Created by Luan Lima on 11/12/26.
//

import Foundation

/// Where the Mousse backend (see `/backend`) lives and who is talking to it.
///
/// Never put the Gemini or Composio keys here — they stay on the server.
/// `apiToken` is only the shared secret that the backend checks in `x-mousse-token`.
/// Local values (LAN IP, Cloud Run URL, `apiToken`, `userId`) should be placed in the
/// gitignored `MousseLocalConfig.plist` (copied from `MousseLocalConfig.example.plist`)
/// or passed via Xcode scheme environment variables.
nonisolated enum MousseBackendConfiguration {
    private static let fallbackLocalURL = URL(string: "http://localhost:8080")!

    private static let localConfig: [String: String] = {
        guard let url = Bundle.main.url(forResource: "MousseLocalConfig", withExtension: "plist"),
              let dict = NSDictionary(contentsOf: url) as? [String: Any]
        else {
            return [:]
        }
        return dict.compactMapValues { ($0 as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }
    }()

    private static func configValue(for key: String) -> String? {
        if let envValue = ProcessInfo.processInfo.environment[key]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !envValue.isEmpty {
            return envValue
        }
        if let plistValue = localConfig[key], !plistValue.isEmpty {
            return plistValue
        }
        return nil
    }

    /// Simulator reaches the Mac via localhost. A physical Watch uses `MOUSSE_DEVICE_BASE_URL`
    /// (LAN IP, dev only, allowed by `NSAllowsLocalNetworking`) or `MOUSSE_BASE_URL` (Cloud Run HTTPS URL).
    static var baseURL: URL {
        if let shared = configValue(for: "MOUSSE_BASE_URL"), let url = URL(string: shared) {
            return url
        }
        #if targetEnvironment(simulator)
        if let sim = configValue(for: "MOUSSE_SIMULATOR_BASE_URL"), let url = URL(string: sim) {
            return url
        }
        return fallbackLocalURL
        #else
        if let device = configValue(for: "MOUSSE_DEVICE_BASE_URL"), let url = URL(string: device) {
            return url
        }
        return fallbackLocalURL
        #endif
    }

    /// Must match `MOUSSE_API_TOKEN` on the server. Empty means the server runs without auth (local dev).
    static var apiToken: String {
        configValue(for: "MOUSSE_API_TOKEN") ?? ""
    }

    /// Identifies whose connected accounts (Gmail, Calendar) the agent may use.
    static var userId: String {
        configValue(for: "MOUSSE_USER_ID") ?? "default-user"
    }

    /// WebSocket endpoint for real-time bidirectional voice streaming (`/live`).
    static var liveWebSocketURL: URL {
        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)!
        components.scheme = (components.scheme == "https") ? "wss" : "ws"
        let trimmedPath = components.path.hasSuffix("/") ? String(components.path.dropLast()) : components.path
        components.path = trimmedPath + "/live"
        components.queryItems = [URLQueryItem(name: "userId", value: userId)]
        return components.url!
    }
}
