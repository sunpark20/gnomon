import CoreAudio
import Foundation
import IOKit

/// Reads the ambient light value published by the built-in display driver.
public struct LuxReader: Sendable {
    public enum ReadError: Error, LocalizedError {
        case serviceNotFound
        case propertyNotFound
        case invalidReading

        public var errorDescription: String? {
            switch self {
            case .serviceNotFound: String(localized: "Built-in display sensor service not found")
            case .propertyNotFound: String(localized: "AmbientBrightness property not found")
            case .invalidReading: String(localized: "Invalid ambient light sensor value")
            }
        }
    }

    public init() {}

    public func currentLux() async throws -> Double {
        try Task.checkCancellation()
        return try Self.resolve(primary: framebufferLux, fallback: HIDLightSensor.read)
    }

    static func resolve(primary: () throws -> Double, fallback: () -> Double?) throws -> Double {
        let result = Result { try primary() }
        if case let .success(lux) = result, lux > 0 { return lux }
        if let lux = fallback(), lux.isFinite, lux > 0 { return lux }
        return try result.get()
    }

    private func framebufferLux() throws -> Double {
        guard let matching = IOServiceMatching("IOMobileFramebufferShim") else {
            throw ReadError.serviceNotFound
        }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            throw ReadError.serviceNotFound
        }
        defer { IOObjectRelease(iterator) }

        while case let service = IOIteratorNext(iterator), service != IO_OBJECT_NULL {
            defer { IOObjectRelease(service) }
            guard Self.isBuiltIn(service) else { continue }
            let value = IORegistryEntryCreateCFProperty(
                service, "AmbientBrightness" as CFString, kCFAllocatorDefault, 0
            )?.takeRetainedValue()
            return try Self.decodeLux(value)
        }
        throw ReadError.serviceNotFound
    }

    private static func isBuiltIn(_ service: io_service_t) -> Bool {
        var parent: io_registry_entry_t = 0
        guard IORegistryEntryGetParentEntry(service, kIOServicePlane, &parent) == KERN_SUCCESS else {
            return false
        }
        defer { IOObjectRelease(parent) }
        let name = IORegistryEntryCreateCFProperty(
            parent, "name" as CFString, kCFAllocatorDefault, 0
        )?.takeRetainedValue() as? Data
        // The IODeviceTree name is NUL-terminated data.
        return name?.prefix(while: { $0 != 0 }).elementsEqual("disp0".utf8) == true
    }

    static func decodeLux(_ value: CFTypeRef?) throws -> Double {
        guard let value else { throw ReadError.propertyNotFound }
        guard CFGetTypeID(value) == CFNumberGetTypeID(), let number = value as? NSNumber,
              let raw = UInt32(exactly: number.doubleValue) else { throw ReadError.invalidReading }
        return Double(raw) / 65536
    }
}

/// Private IOKit event APIs may be unavailable or return no sample on some Macs.
private enum HIDLightSensor {
    typealias Create = @convention(c) (CFAllocator?) -> Unmanaged<CFTypeRef>?
    typealias Services = @convention(c) (CFTypeRef) -> Unmanaged<CFArray>?
    typealias Matches = @convention(c) (CFTypeRef, UInt32, UInt32) -> Bool
    typealias Event = @convention(c) (CFTypeRef, UInt32, CFTypeRef?, UInt32) -> Unmanaged<CFTypeRef>?
    typealias Value = @convention(c) (CFTypeRef, UInt32) -> Double
    typealias Timestamp = @convention(c) (CFTypeRef) -> UInt64

    static func read() -> Double? {
        guard let library = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY) else { return nil }
        defer { dlclose(library) }
        func load<T>(_ name: String) -> T? {
            dlsym(library, name).map { unsafeBitCast($0, to: T.self) }
        }
        guard let create: Create = load("IOHIDEventSystemClientCreateSimpleClient"),
              let services: Services = load("IOHIDEventSystemClientCopyServices"),
              let matches: Matches = load("IOHIDServiceClientConformsTo"),
              let copyEvent: Event = load("IOHIDServiceClientCopyEvent"),
              let value: Value = load("IOHIDEventGetFloatValue"),
              let timestamp: Timestamp = load("IOHIDEventGetTimeStamp"),
              let client = create(nil)?.takeRetainedValue(),
              let devices = services(client)?.takeRetainedValue() else { return nil }

        let als: UInt32 = 12
        for device in devices as NSArray where matches(device as AnyObject, 0xFF00, 4) {
            guard let event = copyEvent(device as AnyObject, als, nil, 0)?.takeRetainedValue() else { continue }
            // A stale cached reading must not resume automatic writes.
            let time = timestamp(event)
            let now = mach_absolute_time()
            guard time > 0, time <= now, AudioConvertHostTimeToNanos(now - time) < 2_000_000_000 else { continue }
            return value(event, als << 16)
        }
        return nil
    }
}
