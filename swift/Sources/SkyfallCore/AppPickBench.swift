import Foundation

// ---------------------------------------------------------------------------
// skyfall bench app-pick: which app does the model say a request needs?
//
// Only that one decision: nothing is opened, clicked or typed. A run can keep
// the model's replies, and --replay grades kept replies without a model.
// "dev" is for tuning, "test" only for reporting; neither is training data.
// ---------------------------------------------------------------------------

struct AppPickCase: Codable, Equatable {
    var id: String
    var split: String
    var request: String
    var front: String
    /// Names of the apps that are right; empty when the request needs none.
    var accept: [String]
}

struct AppPickCases: Codable {
    struct App: Codable {
        var name: String
        var bundleId: String
    }
    /// The apps a reply can name, so that a grade does not depend on the Mac.
    var apps: [App]
    var cases: [AppPickCase]

    var index: AppIndex {
        AppIndex(scanDirs: [], running: apps.map { AppRef(bundleId: $0.bundleId, name: $0.name) })
    }
}

/// What the model was asked and what it said, word for word.
struct AppPickReply: Codable, Equatable {
    var id: String
    var request: String
    var front: String
    var reply: String
    var ms: Double
}

struct AppPickRecording: Codable {
    var label: String
    var machine: String
    var date: String
    var split: String
    var replies: [AppPickReply]
}

struct AppPickGrade: Equatable {
    var id: String
    var request: String
    var accept: [String]
    var reply: String
    var picked: String?
    var isRight: Bool
}

/// Every case needs exactly one reply to the same words: a partial or stale
/// recording is an error, not a score.
func gradeAppPicks(_ cases: [AppPickCase], replies: [AppPickReply], index: AppIndex) throws -> [AppPickGrade] {
    guard !cases.isEmpty else { throw SkyfallError("no cases to grade") }
    let byId = Dictionary(grouping: replies, by: \.id)
    let unknown = Set(byId.keys).subtracting(cases.map(\.id))
    guard unknown.isEmpty else {
        throw SkyfallError("replies to unknown cases: \(unknown.sorted().joined(separator: ", "))")
    }
    return try cases.map { item in
        guard let found = byId[item.id], found.count == 1 else {
            throw SkyfallError("\(item.id) has \(byId[item.id]?.count ?? 0) replies instead of one")
        }
        let reply = found[0]
        guard reply.request == item.request, reply.front == item.front else {
            throw SkyfallError("\(item.id) changed after it was recorded: record it again")
        }
        let words = reply.reply.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        let picked = neededApp(inReply: reply.reply, index: index)?.name
        // Needing no app has to be said: an unknown name is a wrong answer too.
        let isRight = picked.map(item.accept.contains) ?? (item.accept.isEmpty && words.lowercased() == "none")
        return AppPickGrade(
            id: item.id, request: item.request, accept: item.accept, reply: words, picked: picked, isRight: isRight
        )
    }
}

public struct AppPickArgs {
    public var cases: URL
    public var split: String
    public var replay: URL?
    public var model: URL?
    public var label: String
    public var out: URL?
    public var verbose: Bool

    public init(cases: URL, split: String, replay: URL?, model: URL?, label: String, out: URL?, verbose: Bool) {
        self.cases = cases
        self.split = split
        self.replay = replay
        self.model = model
        self.label = label
        self.out = out
        self.verbose = verbose
    }
}

public func benchAppPick(_ args: AppPickArgs) throws {
    let file = try JSONDecoder().decode(AppPickCases.self, from: Data(contentsOf: args.cases))
    let cases = file.cases.filter { $0.split == args.split }
    guard !cases.isEmpty else { throw SkyfallError("no cases in the split \(args.split)") }
    let recording: AppPickRecording
    if let replay = args.replay {
        recording = try JSONDecoder().decode(AppPickRecording.self, from: Data(contentsOf: replay))
        guard recording.split == args.split else {
            throw SkyfallError("the recording is of the split \(recording.split), not \(args.split)")
        }
    } else {
        recording = try recordAppPicks(cases, args: args)
    }
    let grades = try gradeAppPicks(cases, replies: recording.replies, index: file.index)
    for grade in grades where args.verbose || !grade.isRight {
        let wanted = grade.accept.isEmpty ? "none" : grade.accept.joined(separator: " or ")
        print("\(grade.isRight ? "ok   " : "WRONG") \(grade.id) \(grade.request) | said \(grade.reply) | want \(wanted)")
    }
    print("\(recording.label), \(args.split): \(grades.filter(\.isRight).count)/\(grades.count) right")
}

private func recordAppPicks(_ cases: [AppPickCase], args: AppPickArgs) throws -> AppPickRecording {
    let model = try spawnModel(model: resolvedPaths(model: args.model), litertLib: nil, dispatchDir: nil)
    _ = try model.ensureReady()
    let replies = try cases.map { item in
        let started = ContinuousClock.now
        let reply = try appNeededReply(for: item.request, frontApp: item.front, model: model)
        let ms = (ContinuousClock.now - started) / .milliseconds(1)
        return AppPickReply(id: item.id, request: item.request, front: item.front, reply: reply, ms: ms.rounded())
    }
    let recording = AppPickRecording(
        label: args.label, machine: machine(), date: today(), split: args.split, replies: replies
    )
    if let out = args.out {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try (encoder.encode(recording) + Data("\n".utf8)).write(to: out)
    }
    return recording
}
