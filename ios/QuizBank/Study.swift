import Foundation
import SwiftData
import Observation

@Model
final class Attempt {
    var subject: String
    var question: String
    var revision: Int
    var roundID: UUID
    var selected: String
    var correct: Bool
    var date: Date

    init(_ round: Round, _ q: Question, _ choice: String) {
        subject = round.bank.id
        question = q.id
        revision = q.revision
        roundID = round.id
        selected = choice
        correct = choice == q.correctID
        date = Date()
    }
}

@Model
final class ProgressRecord {
    @Attribute(.unique) var key: String
    var favorite = false
    var revision = 0
    var streak = 0
    var lastCorrectRound: UUID?
    var missed = false

    init(key: String) { self.key = key }

    func needsReview(_ q: Question) -> Bool {
        revision > 0 && (revision < q.revision || (missed && streak < 2))
    }

    func record(_ attempt: Attempt) {
        guard attempt.revision >= revision else { return }
        if revision > 0 && revision < attempt.revision { restore() }
        revision = attempt.revision
        if !attempt.correct {
            restore()
        } else if missed && lastCorrectRound != attempt.roundID {
            streak = min(2, streak + 1)
            lastCorrectRound = attempt.roundID
        }
    }

    func restore() {
        missed = true
        streak = 0
        lastCorrectRound = nil
    }
}

enum PracticeKey: Codable, Hashable {
    case all(String)
    case collection(String, String)
    case topic(String, String)
    case temporary
}

struct Round: Codable, Identifiable {
    let id: UUID
    let bank: Bank
    let title: String
    let questions: [Question]
    var index = 0
    var answers: [String: String] = [:]
    // 旧版的练习快照没有这个字段。
    var revealedIDs: Set<String>?

    var practiceKey: PracticeKey?
    var updatedAt: Date?

    var key: PracticeKey {
        if let practiceKey { return practiceKey }
        // 旧版没有分组标识。核对顺序，避免把单题重练认成整个专项。
        let ids = questions.map(\.id)
        if title == "全部题目", ids == bank.questions.map(\.id) { return .all(bank.id) }
        if let group = bank.collections.first(where: { $0.title == title && $0.questionIds == ids }) {
            return .collection(bank.id, group.id)
        }
        if !ids.isEmpty, ids == bank.questions.filter({ $0.topic == title }).map(\.id) {
            return .topic(bank.id, title)
        }
        return .temporary
    }

    var current: Question? { index < questions.count ? questions[index] : nil }
    var finishedCount: Int { answers.count + (revealedIDs?.count ?? 0) }
    var hasFeedback: Bool { finishedCount > index }
    var mistakes: [Question] { questions.filter { answers[$0.id] != nil && answers[$0.id] != $0.correctID } }
    var completed: Bool { index == questions.count }
}

@Model
final class SavedRound {
    var data: Data
    init(data: Data) { self.data = data }
}

@MainActor @Observable
final class Study {
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    private var saved: [PracticeKey: SavedRound] = [:]
    private(set) var rounds: [PracticeKey: Round] = [:]

    var recent: Round? {
        rounds.values.filter { !$0.completed }.max {
            ($0.updatedAt ?? .distantPast) < ($1.updatedAt ?? .distantPast)
        }
    }

    private var records: [String: ProgressRecord] = [:]
    private(set) var round: Round?
    var presenting = false
    var error: String?

    init(container: ModelContainer) throws {
        self.container = container
        context.autosaveEnabled = false
        for mark in try context.fetch(FetchDescriptor<ProgressRecord>()) { records[mark.key] = mark }
        for item in try context.fetch(FetchDescriptor<SavedRound>()) {
            let value = try JSONDecoder().decode(Round.self, from: item.data)
            saved[value.key] = item
            rounds[value.key] = value
        }
        round = recent
    }

    func progress(_ bank: Bank, _ q: Question) -> ProgressRecord? { records[bank.id + "/" + q.id] }

    private func record(_ bank: Bank, _ q: Question) -> ProgressRecord {
        if let existing = progress(bank, q) { return existing }
        let mark = ProgressRecord(key: bank.id + "/" + q.id)
        context.insert(mark)
        records[mark.key] = mark
        return mark
    }

    func toggleFavorite(_ bank: Bank, _ q: Question) {
        record(bank, q).favorite.toggle()
        save()
    }

    func restore(_ bank: Bank, _ q: Question) {
        record(bank, q).restore()
        save()
    }

    func start(_ bank: Bank, _ title: String, _ questions: [Question], key: PracticeKey = .temporary) {
        guard !questions.isEmpty else { return }
        let next = Round(id: UUID(), bank: bank, title: title, questions: questions, practiceKey: key)
        save(next)
        presenting = round?.id == next.id
    }

    func revealAnswer() {
        guard var next = round, let q = next.current, q.kind != .selfCheck, !next.hasFeedback else { return }
        next.revealedIDs = (next.revealedIDs ?? []).union([q.id])
        save(next)
    }

    func answer(_ choice: String) {
        guard var next = round, let q = next.current, !next.hasFeedback,
              q.choices.contains(where: { $0.id == choice }) else { return }
        let attempt = Attempt(next, q, choice)
        context.insert(attempt)
        record(next.bank, q).record(attempt)
        next.answers[q.id] = choice
        save(next)
    }

    func advance() {
        guard var next = round, next.hasFeedback else { return }
        next.index += 1
        save(next)
    }

    func resume(_ target: Round? = nil) {
        guard var next = target ?? recent else { return }
        if next.hasFeedback { next.index += 1 }
        save(next)
        presenting = error == nil
    }

    private func save(_ next: Round? = nil) {
        do {
            guard var next else {
                try context.save()
                return
            }
            next.updatedAt = Date()
            let key = next.key
            let data = try JSONEncoder().encode(next)
            let item: SavedRound
            if let existing = saved[key] {
                item = existing
                item.data = data
            } else {
                item = SavedRound(data: data)
                context.insert(item)
            }
            try context.save()
            saved[key] = item
            rounds[key] = next
            round = next
        } catch {
            context.rollback()
            records = records.filter { $0.value.modelContext != nil }
            self.error = "保存失败，请检查设备存储空间后重试。"
        }
    }
}
