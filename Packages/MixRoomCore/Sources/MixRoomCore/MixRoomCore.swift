// MixRoomCore.swift
// Shared types and utilities for MixRoomVP.
//
// This package provides common types that can be shared between
// the main app target and any future extensions (e.g., widgets, intents).

import Foundation

/// App-wide constants.
public enum MixRoomConstants {
    public static let appName = "MixRoom VP"
    public static let bundleID = "club.themixroom.MixRoomVP"
    public static let cdnHost = "stream.themixroom.club"

    /// Supported video container UTIs for local import.
    public static let supportedVideoUTIs = [
        "public.movie",
        "public.mpeg-4",
        "com.apple.quicktime-movie"
    ]
}

/// Lightweight logger for debug builds.
public enum MRLog {
    public static func info(_ message: String, file: String = #file, line: Int = #line) {
        #if DEBUG
        let filename = (file as NSString).lastPathComponent
        print("[MixRoom] \(filename):\(line) – \(message)")
        #endif
    }

    public static func error(_ message: String, file: String = #file, line: Int = #line) {
        let filename = (file as NSString).lastPathComponent
        print("[MixRoom ERROR] \(filename):\(line) – \(message)")
    }
}
