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

struct Round: Codable, Identifiable {
    let id: UUID
    let bank: Bank
    let title: String
    let questions: [Question]
    var index = 0
    var answers: [String: String] = [:]
    // 旧版的练习快照没有这个字段。
    var revealedIDs: Set<String>?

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
    private var saved: SavedRound?
    private var records: [String: ProgressRecord] = [:]
    private(set) var round: Round?
    var presenting = false
    var error: String?

    init(container: ModelContainer) throws {
        self.container = container
        context.autosaveEnabled = false
        for mark in try context.fetch(FetchDescriptor<ProgressRecord>()) { records[mark.key] = mark }
        saved = try context.fetch(FetchDescriptor<SavedRound>()).first
        if let saved { round = try JSONDecoder().decode(Round.self, from: saved.data) }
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

    func start(_ bank: Bank, _ title: String, _ questions: [Question]) {
        guard !questions.isEmpty else { return }
        let next = Round(id: UUID(), bank: bank, title: title, questions: questions)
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

    func resume() {
        if round?.hasFeedback == true { advance() }
        presenting = round != nil
    }

    private func save(_ next: Round? = nil) {
        do {
            var snapshot = saved
            if let next {
                let data = try JSONEncoder().encode(next)
                if let saved { saved.data = data }
                else {
                    let item = SavedRound(data: data)
                    context.insert(item)
                    snapshot = item
                }
            }
            try context.save()
            saved = snapshot
            if let next { round = next }
        } catch {
            context.rollback()
            records = records.filter { $0.value.modelContext != nil }
            self.error = "保存失败，请检查设备存储空间后重试。"
        }
    }
}
