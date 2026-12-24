import Foundation
import CryptoKit
import Observation

struct Catalog: Decodable {
    let schemaVersion: Int
    let subjects: [Entry]

    static func read(_ data: Data) throws -> Catalog {
        let catalog = try JSONDecoder().decode(Self.self, from: data)
        guard catalog.schemaVersion == 1, !catalog.subjects.isEmpty,
              Set(catalog.subjects.map(\.id)).count == catalog.subjects.count,
              catalog.subjects.allSatisfy({ $0.valid }) else { throw BankError.invalid }
        return catalog
    }
}

enum BankError: LocalizedError {
    case invalid
    var errorDescription: String? { "题库格式或校验值不符，请检查文件或升级轻题。" }
}

struct Entry: Codable, Identifiable {
    let id, title, path, sha256: String
    let version, count: Int

    var valid: Bool {
        !id.isEmpty && id.allSatisfy { "abcdefghijklmnopqrstuvwxyz0123456789-".contains($0) }
            && version > 0 && count > 0 && !title.isEmpty && path == "banks/\(id)-v\(version).json"
    }

    func decode(_ data: Data) throws -> Bank {
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        guard valid, digest == sha256 else { throw BankError.invalid }
        let bank = try JSONDecoder().decode(Bank.self, from: data)
        let ids = Set(bank.questions.map(\.id))
        let passages = Set(bank.passages.map(\.id))
        guard bank.schemaVersion == 1, bank.id == id, bank.title == title, bank.version == version,
              bank.questions.count == count, ids.count == count,
              passages.count == bank.passages.count,
              bank.passages.allSatisfy(\.valid),
              Set(bank.collections.map(\.id)).count == bank.collections.count,
              bank.collections.allSatisfy({ group in
                  let members = Set(group.questionIds)
                  return !group.id.isEmpty && !group.title.isBlank && !members.isEmpty
                      && members.count == group.questionIds.count && members.isSubset(of: ids)
              }),
              bank.questions.allSatisfy({ q in
                  q.valid && (q.passageId.map { passages.contains($0) } ?? true)
              }) else { throw BankError.invalid }
        return bank
    }
}

private extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

struct Bank: Identifiable, Codable {
    struct Passage: Codable, Identifiable {
        struct Sentence: Codable {
            let text, translation: String
        }
        let id, text: String
        let sentences: [Sentence]?

        var valid: Bool {
            guard !id.isEmpty, !text.isBlank else { return false }
            guard let sentences else { return true }
            return sentences.allSatisfy { !$0.text.isBlank && !$0.translation.isBlank }
                && sentences.map(\.text).joined(separator: " ") == text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        }
    }
    struct Group: Codable, Identifiable {
        let id, title: String
        let questionIds: [String]
    }
    let id, title: String
    let version, schemaVersion: Int
    let questions: [Question]
    let passages: [Passage]
    let collections: [Group]
    let glossary: [String: String]?
    let phonetics: [String: String]?

    func annotated(_ question: Question) -> Question {
        questions.first { $0.id == question.id && $0.revision == question.revision } ?? question
    }

    func annotated(_ passage: Passage) -> Passage {
        passages.first { $0.id == passage.id && $0.text == passage.text && $0.sentences != nil } ?? passage
    }

    var topics: [String] { Set(questions.map(\.topic)).sorted() }

    func ordered(_ ids: [String]) -> [Question] {
        let byID = Dictionary(uniqueKeysWithValues: questions.map { ($0.id, $0) })
        return ids.compactMap { byID[$0] }
    }

    func randomTen() -> [Question] {
        var singles = questions.filter { $0.passageId == nil }.shuffled()
        var groups = passages.map { passage in questions.filter { $0.passageId == passage.id } }.shuffled()
        var result: [Question] = []
        while result.count < 10 {
            let space = 10 - result.count
            if let index = groups.firstIndex(where: { !$0.isEmpty && $0.count <= space }),
               singles.count < space || Int.random(in: 0..<space) == 0 {
                result += groups.remove(at: index)
            } else if let q = singles.popLast() {
                result.append(q)
            } else {
                break
            }
        }
        return result
    }
}

// 使用原文切片区分同形词，例如 to read 与 be read。
func pronunciation(of word: Substring, phonetics: [String: String]) -> String? {
    let key = word.lowercased()
    let before = word.base[..<word.startIndex].reversed().drop(while: \.isWhitespace).prefix(while: \.isLetter)
    let after = word.base[word.endIndex...].drop(while: \.isWhitespace).prefix(while: \.isLetter)
    if let ipa = phonetics["\(String(before.reversed()).lowercased()) [\(key)]"] { return ipa }
    if let ipa = phonetics["[\(key)] \(after.lowercased())"] { return ipa }
    return phonetics[String(word)] ?? phonetics[key]
}

// 普通词由语音系统整词朗读。只对需要消歧的单音节词指定读音。
func speechHint(for word: String, ipa: String?) -> String? {
    switch word.lowercased() {
    case "read", "use", "used", "close", "live", "lives":
        return ipa?.replacingOccurrences(of: "ː", with: "")
    default:
        return nil
    }
}

struct Question: Identifiable, Codable {
    enum Kind: String, Codable { case choice, judge, selfCheck }
    struct Option: Identifiable, Codable {
        let id, text: String
    }
    let id, topic, prompt, source: String
    let kind: Kind
    let revision: Int
    let code, passageId, explanation, reference, answerId: String?
    let translation, evidence, evidenceTranslation, tip, pitfall: String?
    let answer: Bool?
    let options: [Option]?

    var choices: [Option] {
        switch kind {
        case .choice: options ?? []
        case .judge: [Option(id: "true", text: "正确"), Option(id: "false", text: "错误")]
        case .selfCheck: [Option(id: "yes", text: "掌握了"), Option(id: "no", text: "再练一次")]
        }
    }

    var correctID: String {
        switch kind {
        case .choice: answerId ?? ""
        case .judge: answer.map { String($0) } ?? ""
        case .selfCheck: "yes"
        }
    }

    var valid: Bool {
        guard !id.isBlank, !topic.isBlank, !prompt.isBlank, revision > 0 else { return false }
        if kind == .selfCheck { return reference?.isBlank == false }
        let ids = Set(choices.map(\.id))
        let texts = Set(choices.map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) })
        return ids.count >= 2 && ids.count == choices.count && texts.count == choices.count
            && !ids.contains(where: \.isBlank) && !texts.contains("") && ids.contains(correctID)
    }
}

private struct CachedBank: Codable {
    let entry: Entry
    let data: Data
}

@MainActor @Observable
final class Library {
    let repository = Bundle.main.object(forInfoDictionaryKey: "QuizRepository") as? String ?? "wygkzqa/quiz-bank"
    private let directory: URL
    private(set) var banks: [Bank] = []
    var busy = false
    var failure: String?
    var failed: [Entry] = []
    var checked = UserDefaults.standard.object(forKey: "checked") as? Date
    var automatic = UserDefaults.standard.object(forKey: "automatic") as? Bool ?? true {
        didSet { UserDefaults.standard.set(automatic, forKey: "automatic") }
    }

    init(base: URL = Bundle.main.bundleURL, directory: URL = URL.applicationSupportDirectory.appending(path: "Banks")) {
        self.directory = directory
        do {
            let catalog = try Catalog.read(Data(contentsOf: base.appending(path: "catalog.json")))
            for item in catalog.subjects {
                install(try item.decode(Data(contentsOf: base.appending(path: item.path))))
            }
        } catch { failure = "内置题库读取失败，请尝试更新。" }
        for file in (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? [] {
            do {
                let cached = try JSONDecoder().decode(CachedBank.self, from: Data(contentsOf: file))
                install(try cached.entry.decode(cached.data))
            } catch { failure = "本机题库损坏，请重新检查更新。" }
        }
    }

    private func install(_ bank: Bank) {
        if let i = banks.firstIndex(where: { $0.id == bank.id }) {
            if banks[i].version < bank.version { banks[i] = bank }
        } else {
            banks.append(bank)
            banks.sort { $0.id > $1.id }
        }
    }

    private func fetch(_ path: String, session: URLSession) async throws -> Data {
        guard let raw = URL(string: "https://raw.githubusercontent.com/\(repository)/main/\(path)"),
              let api = URL(string: "https://api.github.com/repos/\(repository)/contents/\(path)?ref=main")
        else { throw URLError(.badURL) }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: URLRequest(url: raw, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12))
        } catch let error as URLError where [.secureConnectionFailed, .cannotFindHost, .cannotConnectToHost, .timedOut, .networkConnectionLost].contains(error.code) {
            var request = URLRequest(url: api, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
            request.setValue("application/vnd.github.raw+json", forHTTPHeaderField: "Accept")
            (data, response) = try await session.data(for: request)
        }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    func update(manual: Bool = false, retry: Entry? = nil, session: URLSession = .shared) async {
        guard !busy else { return }
        if !manual {
            guard automatic else { return }
            if let checked, failure == nil, failed.isEmpty, Date().timeIntervalSince(checked) < 6 * 3600 { return }
        }
        busy = true
        defer { busy = false }
        let entries: [Entry]
        if let retry {
            entries = [retry]
            failed.removeAll { $0.id == retry.id }
        } else {
            do {
                entries = try Catalog.read(await fetch("catalog.json", session: session)).subjects
                failed = []
                failure = nil
            } catch {
                failure = "检查失败，仍可使用本机题库。\n\(error.localizedDescription)"
                return
            }
        }
        for item in entries {
            if banks.contains(where: { $0.id == item.id && $0.version >= item.version }) { continue }
            do {
                let data = try await fetch(item.path, session: session)
                let bank = try item.decode(data)
                let cache = try JSONEncoder().encode(CachedBank(entry: item, data: data))
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try cache.write(to: directory.appending(path: "\(item.id).json"), options: .atomic)
                install(bank)
            } catch { failed.append(item) }
        }
        if failed.isEmpty && failure == nil {
            checked = Date()
            UserDefaults.standard.set(checked, forKey: "checked")
        }
    }
}
