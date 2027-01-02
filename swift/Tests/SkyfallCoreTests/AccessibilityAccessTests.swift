import CoreFoundation
import Testing
@testable import SkyfallCore

@Suite struct AccessibilityAccessTests {
    @Test func findsTheAllAppsConstantsWhereMacOSHasThem() {
        for name in ["kAXTrustedCheckOptionTargetBundleIdentifier", "kAXTrustedCheckTargetAllApplications"] {
            #expect((AccessibilityAccess.systemConstant(name) != nil) == AccessibilityAccess.isSplit)
        }
        #expect(AccessibilityAccess.systemConstant("kAXNoSuchConstant") == nil)
    }
}

@Suite struct AccessibilityAccessPerAppTests {
    private let allApps = "all-apps" as CFString

    private func granted(_ bundle: String?, picked: Set<String>, allAppsGranted: Bool = false,
                         trusted: Bool = true, split: Bool = true) -> Bool {
        AccessibilityAccess.isGranted(
            bundleIdentifier: bundle, allAppsTarget: split ? allApps : nil,
            anyApp: { trusted },
            forTarget: { target in
                target == allApps ? allAppsGranted : picked.contains(target as String)
            }
        )
    }

    @Test func accessToSomeAppsCoversOnlyThoseApps() {
        #expect(granted("com.apple.mail", picked: ["com.apple.mail"]))
        #expect(!granted("com.apple.Safari", picked: ["com.apple.mail"]))
        #expect(!granted(nil, picked: ["com.apple.mail"]))
    }

    @Test func accessToEveryAppCoversAnyApp() {
        #expect(granted("com.apple.Safari", picked: [], allAppsGranted: true))
        #expect(granted(nil, picked: [], allAppsGranted: true))
    }

    @Test func noAccessCoversNothing() {
        #expect(!granted("com.apple.mail", picked: ["com.apple.mail"], allAppsGranted: true, trusted: false))
    }

    @Test func beforeTheSplitAccessIsAllOrNothing() {
        #expect(granted("com.apple.Safari", picked: [], split: false))
        #expect(!granted("com.apple.Safari", picked: [], trusted: false, split: false))
    }

    @Test func theRefusalNamesTheAppAndThePane() {
        let message = AccessibilityAccess.refusal(appName: "Notes").description
        #expect(message.contains("Notes"))
        #expect(message.contains(AccessibilityAccess.paneName))
    }
}
