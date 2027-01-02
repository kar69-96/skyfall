import AppKit
import ApplicationServices
import Foundation

/// Accessibility access as macOS 27.3 grants it: to every app ("System & App
/// Protection Override") or only to the apps the user picks. Either is enough:
/// Skyfall reads and controls the apps it has access to, and says so for the
/// others. `AXIsProcessTrusted()` is true for either, so it cannot say whether
/// one app is allowed.
public enum AccessibilityAccess {
    /// macOS 27.3 split the permission and renamed its pane.
    public static var isSplit: Bool {
        if #available(macOS 27.3, *) { return true }
        return false
    }

    /// The pane that grants access, as this macOS names it.
    public static var paneName: String {
        isSplit ? "System & App Protection Override" : "Device Control and Data Access"
    }

    /// Whether Skyfall has access to at least one app: what setup needs.
    public static func isGrantedForAnyApp() -> Bool { AXIsProcessTrusted() }

    /// Ask for access. Up to 27.2 macOS shows its dialog; from 27.3 it shows
    /// none to an app without Apple's assistive entitlement.
    public static func request() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt" as CFString: true] as CFDictionary)
    }

    /// Whether Skyfall may read and control the app running as `pid`. Checked
    /// before every call to that app: macOS 27.3 takes a refused call for a
    /// permission request.
    public static func isGranted(pid: pid_t) -> Bool {
        isGranted(bundleIdentifier: NSRunningApplication(processIdentifier: pid)?.bundleIdentifier)
    }

    /// Whether Skyfall may read and control the app with this bundle
    /// identifier, running or not.
    public static func isGranted(bundleIdentifier: String?) -> Bool {
        isGranted(
            bundleIdentifier: bundleIdentifier,
            allAppsTarget: isSplit ? systemConstant("kAXTrustedCheckTargetAllApplications") : nil,
            anyApp: AXIsProcessTrusted, forTarget: isGranted(forTarget:)
        )
    }

    /// The error for a walk without any Accessibility access.
    public static var missing: SkyfallError {
        SkyfallError("Accessibility permission required: System Settings > Privacy & Security > \(paneName)")
    }

    /// A walk of one app Skyfall has no access to, while others are allowed.
    public struct Refusal: Error, CustomStringConvertible, Equatable {
        public let appName: String

        public init(appName: String) { self.appName = appName }

        public var description: String {
            "Skyfall has no Accessibility access to \(appName). Add \(appName) for Skyfall in System Settings > Privacy & Security > \(AccessibilityAccess.paneName)."
        }
    }

    /// The decision, with the system's answers passed in. Without a target
    /// for every app (before 27.3) access is all or nothing; from 27.3 access
    /// to every app covers any app, and otherwise the app's bundle must be one
    /// the user picked.
    static func isGranted(
        bundleIdentifier: String?, allAppsTarget: CFString?,
        anyApp: () -> Bool, forTarget: (CFString) -> Bool
    ) -> Bool {
        guard anyApp() else { return false }
        guard let allAppsTarget else { return true }
        if forTarget(allAppsTarget) { return true }
        guard let bundleIdentifier else { return false }
        return forTarget(bundleIdentifier as CFString)
    }

    /// Whether access covers `target`: a bundle identifier, or the constant
    /// for every app.
    private static func isGranted(forTarget target: CFString) -> Bool {
        // The literal is the C constant kAXTrustedCheckOptionPrompt; importing
        // it as a var would trip Swift 6's shared-mutable-state check.
        var options: [CFString: Any] = ["AXTrustedCheckOptionPrompt" as CFString: false]
        if let key = systemConstant("kAXTrustedCheckOptionTargetBundleIdentifier") {
            options[key] = target
        }
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    /// A CFString constant of the running macOS, or nil before 27.3. Looked up
    /// by name because the SDKs before Xcode 27.3 do not declare it.
    static func systemConstant(_ name: String) -> CFString? {
        // -2 is RTLD_DEFAULT, a macro Swift does not import.
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), name) else { return nil }
        return symbol.load(as: Optional<Unmanaged<CFString>>.self)?.takeUnretainedValue()
    }
}
