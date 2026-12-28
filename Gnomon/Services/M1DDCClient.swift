//
//  M1DDCClient.swift
//  Gnomon
//
//  DDC client using native IOAVService (Apple Silicon).
//  No external binary dependency — replaces the old m1ddc shell-out.
//

import CoreGraphics
import Foundation

public struct M1DDCClient: Sendable {
    public enum ClientError: Error, LocalizedError {
        case displayNotFound(slot: Int)
        case ddcReadFailed
        case ddcWriteFailed

        public var errorDescription: String? {
            String(localized: message)
        }

        var diagnosticDescription: String {
            var resource = message
            resource.locale = Locale(identifier: "en")
            return String(localized: resource)
        }

        private var message: LocalizedStringResource {
            switch self {
            case let .displayNotFound(slot):
                "Display at slot \(slot) not found"
            case .ddcReadFailed:
                "DDC read failed — check monitor connection"
            case .ddcWriteFailed:
                "DDC write failed — check monitor connection"
            }
        }
    }

    public init() {}

    // MARK: - Discovery

    /// Cheap check before background retries. Include mirrors and external-only setups.
    static func hasOnlineExternalDisplay() -> Bool {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success else { return true }
        guard count > 0 else { return false }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        let capacity = count
        guard CGGetOnlineDisplayList(capacity, &displays, &count) == .success else { return true }
        return displays.prefix(Int(count)).contains { CGDisplayIsBuiltin($0) == 0 }
    }

    public func listDisplays() async throws -> [MonitorID] {
        let displays = await Task.detached {
            NativeDDC.discoverDisplays()
        }.value

        return displays.enumerated().map { index, display in
            MonitorID(
                slot: index + 1,
                displayName: display.name,
                uuid: String(display.entryID)
            )
        }
    }

    // MARK: - Brightness

    public func getBrightness(on monitor: MonitorID) async throws -> Int {
        let entryID = try entryID(for: monitor)
        return try await Task.detached {
            guard let value = NativeDDC.readVCP(.brightness, entryID: entryID) else {
                throw ClientError.ddcReadFailed
            }
            return value
        }.value
    }

    public func setBrightness(_ value: Int, on monitor: MonitorID) async throws {
        let entryID = try entryID(for: monitor)
        let clamped = min(max(value, 0), 100)
        try await Task.detached {
            guard NativeDDC.writeVCP(.brightness, value: clamped, entryID: entryID) else {
                throw ClientError.ddcWriteFailed
            }
        }.value
    }

    // MARK: - Contrast

    public func getContrast(on monitor: MonitorID) async throws -> Int {
        let entryID = try entryID(for: monitor)
        return try await Task.detached {
            guard let value = NativeDDC.readVCP(.contrast, entryID: entryID) else {
                throw ClientError.ddcReadFailed
            }
            return value
        }.value
    }

    public func setContrast(_ value: Int, on monitor: MonitorID) async throws {
        let entryID = try entryID(for: monitor)
        let clamped = min(max(value, 0), 100)
        try await Task.detached {
            guard NativeDDC.writeVCP(.contrast, value: clamped, entryID: entryID) else {
                throw ClientError.ddcWriteFailed
            }
        }.value
    }

    // MARK: - Internals

    private func entryID(for monitor: MonitorID) throws -> UInt64 {
        guard let id = UInt64(monitor.uuid) else {
            throw ClientError.displayNotFound(slot: monitor.slot)
        }
        return id
    }
}
