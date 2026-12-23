import CryptoKit
import Foundation
import SwiftData

@main
struct StudyChecks {
    @MainActor static func main() async throws {
        let base = URL(filePath: "docs/题库仓库")
        let raw = try Data(contentsOf: base.appending(path: "catalog.json"))
        let catalog = try Catalog.read(raw)
        try await checkUpdates(base)
        let badPath = String(decoding: raw, as: UTF8.self).replacingOccurrences(of: "banks/", with: "../")
        precondition((try? Catalog.read(Data(badPath.utf8))) == nil)
        for entry in catalog.subjects {
            let data = try Data(contentsOf: base.appending(path: entry.path))
            let bank = try entry.decode(data)
            precondition((try? entry.decode(data + Data([0]))) == nil)
            if bank.id == "english3" {
                precondition(bank.ordered(bank.collections[0].questionIds).count == 100)
                for _ in 0..<200 {
                    let sample = bank.randomTen()
                    precondition(Set(sample.map(\.id)).count == 10)
                    for id in Set(sample.compactMap(\.passageId)) {
                        precondition(sample.filter { $0.passageId == id }.count == 5)
                    }
                }
            }
            let config = ModelConfiguration(isStoredInMemoryOnly: true)
            let container = try ModelContainer(for: ProgressRecord.self, SavedRound.self, Attempt.self, configurations: config)
            let study = try Study(container: container)
            let first = bank.questions[0]
            let wrong = first.choices.first { $0.id != first.correctID }!
            study.start(bank, "测试", bank.questions)
            study.toggleFavorite(bank, first)
            study.answer(wrong.id)
            study.answer(first.correctID)
            let restored = try Study(container: container)
            precondition(restored.round?.answers[first.id] == wrong.id)
            precondition(restored.progress(bank, first)?.favorite == true)
            restored.resume()
            precondition(restored.round?.current?.id == bank.questions[1].id)
            for n in 1...2 {
                restored.start(bank, "重练", [first])
                restored.answer(first.correctID)
                restored.advance()
                precondition(restored.round?.completed == true)
                precondition(restored.progress(bank, first)?.needsReview(first) == (n < 2))
            }
            let attempts = try container.mainContext.fetch(FetchDescriptor<Attempt>())
            precondition(attempts.count == 3)
            let revised = String(decoding: try JSONEncoder().encode(first), as: UTF8.self)
                .replacingOccurrences(of: "\"revision\":1", with: "\"revision\":2")
            let q2 = try JSONDecoder().decode(Question.self, from: Data(revised.utf8))
            precondition(restored.progress(bank, q2)?.needsReview(q2) == true)
            restored.restore(bank, first)
            precondition(restored.progress(bank, first)?.needsReview(first) == true)
            let choice = bank.questions.first { $0.kind == .choice }!
            let judge = bank.questions.first { $0.kind == .judge }!
            restored.start(bank, "只看答案", [choice, judge])
            restored.revealAnswer()
            restored.revealAnswer()
            restored.answer(choice.correctID)
            let resumed = try Study(container: container)
            precondition(resumed.round?.finishedCount == 1 && resumed.round?.answers.isEmpty == true)
            resumed.resume()
            precondition(resumed.round?.current?.id == judge.id && resumed.round?.hasFeedback == false)
            resumed.revealAnswer()
            resumed.advance()
            precondition(resumed.round?.completed == true && resumed.round?.mistakes.isEmpty == true)
            precondition(resumed.round?.revealedIDs == [choice.id, judge.id])
            precondition(resumed.progress(bank, first)?.streak == 0)
            precondition(resumed.progress(bank, judge) == nil)
            if let translation = bank.questions.first(where: { $0.kind == .selfCheck }) {
                resumed.start(bank, "自评", [translation])
                resumed.revealAnswer()
                precondition(resumed.round?.hasFeedback == false)
            }
            let count = try container.mainContext.fetchCount(FetchDescriptor<Attempt>())
            precondition(count == 3)
            print("通过 · \(bank.title) · \(bank.questions.count) 题")
        }
    }
}

private final class MockGitHub: URLProtocol, @unchecked Sendable {
    static var files: [String: Data] = [:]
    static var requests: [String] = []
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let url = request.url!
        Self.requests.append(url.lastPathComponent)
        guard let data = Self.files[url.lastPathComponent] else {
            client?.urlProtocol(self, didFailWithError: URLError(.timedOut))
            return
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
}

@MainActor
private func checkUpdates(_ base: URL) async throws {
    let cache = URL.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: cache) }
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [MockGitHub.self]
    let session = URLSession(configuration: config)
    let library = Library(base: base, directory: cache)
    precondition(library.banks.count == 2)
    let original = library.banks.first { $0.id == "c" }!
    let data = try Data(contentsOf: base.appending(path: "banks/c-v1.json"))
    let v2 = Data(String(decoding: data, as: UTF8.self).replacingOccurrences(of: "\"version\": 1", with: "\"version\": 2").utf8)
    let digest = SHA256.hash(data: v2).map { String(format: "%02x", $0) }.joined()
    var catalog = try JSONSerialization.jsonObject(with: Data(contentsOf: base.appending(path: "catalog.json"))) as! [String: Any]
    var entries = catalog["subjects"] as! [[String: Any]]
    entries[0]["version"] = 2
    entries[0]["path"] = "banks/c-v2.json"
    entries[0]["sha256"] = digest
    catalog["subjects"] = entries
    MockGitHub.files = ["catalog.json": try JSONSerialization.data(withJSONObject: catalog), "c-v2.json": data]
    await library.update(manual: true, session: session)
    precondition(library.failed.count == 1 && library.banks.last?.version == 1)
    precondition(MockGitHub.requests == ["catalog.json", "c-v2.json"])
    MockGitHub.files["c-v2.json"] = v2
    await library.update(manual: true, retry: library.failed.first, session: session)
    precondition(library.failed.isEmpty && library.banks.last?.version == 2 && original.version == 1)
    let reopened = Library(base: base, directory: cache)
    MockGitHub.files = [:]
    await reopened.update(manual: true, session: session)
    precondition(reopened.failure != nil && reopened.banks.last?.version == 2)
    print("通过 · 离线首启、按科更新、损坏拦截、重试、重启和超时回退")
}
