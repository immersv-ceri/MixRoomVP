// CDNConfig.swift
// Cloudflare CDN configuration for MV-HEVC HLS streaming.

import Foundation

/// Reads CDN parameters from `CDNConfig.plist` bundled in the app.
///
/// Expected plist keys:
///   - `BaseURL`       : String – e.g. "https://stream.themixroom.club"
///   - `SignedTokens`   : Bool   – whether requests need a Cloudflare signed URL token
///   - `TokenEndpoint`  : String – optional back-end endpoint that vends short-lived tokens
struct CDNConfig: Sendable {

    static let shared = CDNConfig()

    let baseURL: URL
    let usesSignedTokens: Bool
    let tokenEndpoint: URL?

    private init() {
        guard let path = Bundle.main.path(forResource: "CDNConfig", ofType: "plist"),
              let dict = NSDictionary(contentsOfFile: path) as? [String: Any],
              let base = dict["BaseURL"] as? String,
              let url  = URL(string: base)
        else {
            // Fallback – overridable at runtime via AppModel.cdnBaseURL
            self.baseURL           = URL(string: "https://stream.themixroom.club")!
            self.usesSignedTokens  = false
            self.tokenEndpoint     = nil
            return
        }

        self.baseURL          = url
        self.usesSignedTokens = (dict["SignedTokens"] as? Bool) ?? false

        if let ep = dict["TokenEndpoint"] as? String {
            self.tokenEndpoint = URL(string: ep)
        } else {
            self.tokenEndpoint = nil
        }
    }
}
