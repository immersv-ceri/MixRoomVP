// CDNStreamLoader.swift
// Fetches HLS manifest URLs from the Cloudflare CDN, optionally with signed tokens.

import Foundation

/// Provides resolved, playback-ready HLS URLs for content hosted on Cloudflare.
actor CDNStreamLoader {

    private let config = CDNConfig.shared

    /// Available stream entries fetched from the CDN catalog endpoint.
    struct StreamEntry: Identifiable, Sendable, Codable {
        let id: String            // unique slug, e.g. "mixroom-live-001"
        let title: String
        let hlsManifestPath: String   // relative to CDN base, e.g. "/vod/abc/master.m3u8"
        let thumbnailPath: String?
        let durationSeconds: Double?
    }

    // MARK: – Catalog

    /// Fetches the stream catalog JSON from `<baseURL>/api/catalog.json`.
    func fetchCatalog() async throws -> [StreamEntry] {
        let catalogURL = config.baseURL.appendingPathComponent("api/catalog.json")
        let (data, response) = try await URLSession.shared.data(from: catalogURL)

        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw CDNError.catalogFetchFailed
        }

        return try JSONDecoder().decode([StreamEntry].self, from: data)
    }

    // MARK: – Resolve playback URL

    /// Returns a fully-qualified HLS URL, appending a signed token if needed.
    func resolvePlaybackURL(for entry: StreamEntry) async throws -> URL {
        let base = config.baseURL.appendingPathComponent(entry.hlsManifestPath)

        guard config.usesSignedTokens, let tokenEP = config.tokenEndpoint else {
            return base
        }

        // Request a short-lived token from the signing service.
        var req = URLRequest(url: tokenEP)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body = try JSONEncoder().encode(["path": entry.hlsManifestPath])
        req.httpBody = body

        let (data, _) = try await URLSession.shared.data(for: req)
        let tokenResponse = try JSONDecoder().decode(TokenResponse.self, from: data)

        guard var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            throw CDNError.invalidURL
        }
        components.queryItems = [URLQueryItem(name: "token", value: tokenResponse.token)]
        guard let signed = components.url else { throw CDNError.invalidURL }
        return signed
    }

    // MARK: – Private types

    private struct TokenResponse: Codable {
        let token: String
        let expiresIn: Int
    }
}

enum CDNError: Error, LocalizedError {
    case catalogFetchFailed
    case invalidURL
    case tokenRequestFailed

    var errorDescription: String? {
        switch self {
        case .catalogFetchFailed:  return "Failed to load stream catalog from CDN."
        case .invalidURL:          return "Could not construct a valid playback URL."
        case .tokenRequestFailed:  return "Signed-token request failed."
        }
    }
}
