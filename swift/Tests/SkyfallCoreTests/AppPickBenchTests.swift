import Foundation
import Testing
@testable import SkyfallCore

@Suite struct AppPickBenchTests {
    private let index = AppIndex(scanDirs: [], running: [
        AppRef(bundleId: "com.apple.Safari", name: "Safari"),
        AppRef(bundleId: "com.apple.weather", name: "Weather"),
    ])
    private let search = AppPickCase(
        id: "a", split: "dev", request: "search up weather in springfield in safari", front: "Xcode", accept: ["Safari"]
    )
    private let thanks = AppPickCase(id: "b", split: "dev", request: "thanks", front: "Xcode", accept: [])

    private func said(_ reply: String, to item: AppPickCase) -> AppPickReply {
        AppPickReply(id: item.id, request: item.request, front: item.front, reply: reply, ms: 1)
    }

    private func isRight(_ reply: String, to item: AppPickCase) throws -> Bool {
        try gradeAppPicks([item], replies: [said(reply, to: item)], index: index)[0].isRight
    }

    @Test func theTopicOfASearchIsNotItsApp() throws {
        #expect(try isRight("Safari.\n", to: search))
        #expect(try !isRight("Weather", to: search))
        #expect(try !isRight("none", to: search))
    }

    @Test func needingNoAppHasToBeSaid() throws {
        #expect(try isRight("None.", to: thanks))
        #expect(try !isRight("Safari", to: thanks))
        #expect(try !isRight("Some Unknown App", to: thanks))
        #expect(try !isRight("", to: thanks))
    }

    @Test func anIncompleteOrStaleRecordingIsNoScore() {
        let reply = said("Safari", to: search)
        var stale = reply
        stale.request = "search up weather"
        for replies in [[], [reply, reply], [stale], [reply, said("none", to: thanks)]] {
            #expect(throws: SkyfallError.self) { try gradeAppPicks([search], replies: replies, index: index) }
        }
        #expect(throws: SkyfallError.self) { try gradeAppPicks([], replies: [], index: index) }
    }

    @Test func theCasesCanBeGraded() throws {
        let file = try JSONDecoder().decode(
            AppPickCases.self, from: Data(contentsOf: repoRoot().appendingPathComponent("bench/app-pick/cases.json"))
        )
        #expect(Set(file.cases.map(\.split)) == ["dev", "test"])
        #expect(Set(file.cases.map(\.id)).count == file.cases.count)
        #expect(Set(file.cases.map { $0.request.lowercased() }).count == file.cases.count)
        for name in file.cases.flatMap(\.accept) {
            #expect(neededApp(inReply: name, index: file.index)?.name == name)
        }
    }
}
