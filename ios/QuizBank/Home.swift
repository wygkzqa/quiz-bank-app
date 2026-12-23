import SwiftUI

struct HomeView: View {
    @Environment(Library.self) private var library
    @Environment(Study.self) private var study
    @State private var random = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text("练习").font(.largeTitle.bold())
                    Spacer()
                    if library.busy {
                        ProgressView()
                    } else if library.failure != nil || !library.failed.isEmpty || library.checked == nil {
                        Label("本机题库", systemImage: "internaldrive").detail()
                    } else {
                        Label("已同步", systemImage: "checkmark.icloud").font(.subheadline.bold()).foregroundStyle(Color.brand)
                    }
                }
                if let round = study.recent {
                    hero(round.bank, title: round.title, done: round.finishedCount, total: round.questions.count,
                         button: round.finishedCount == round.questions.count ? "查看结果" : "继续第 \(round.finishedCount + 1) 题") {
                        study.resume()
                    }
                }
                SectionCard(title: "我的科目") {
                    ForEach(library.banks) { bank in
                        if bank.id != library.banks.first?.id { Divider() }
                        NavigationLink {
                            SubjectView(bankID: bank.id)
                        } label: {
                            HStack(spacing: 12) {
                                SubjectIcon(bank: bank)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(bank.title).bold()
                                    let count = bank.questions.filter { study.progress(bank, $0)?.revision == $0.revision }.count
                                    let extra = bank.passages.isEmpty ? "" : " · \(bank.passages.count) 篇阅读"
                                    Text(count == 0 ? "\(bank.questions.count) 题\(extra)" : "已答 \(count) / \(bank.questions.count) 题").detail()
                                }
                                Spacer()
                                Image(systemName: "chevron.right").detail()
                            }.contentShape(Rectangle())
                        }
                        .accessibilityIdentifier("bank-" + bank.id)
                    }
                }
                if study.recent == nil, let bank = library.banks.first(where: { !$0.collections.isEmpty }),
                   let group = bank.collections.first, study.rounds[.collection(bank.id, group.id)] == nil {
                    hero(bank, title: group.title, done: 0, total: group.questionIds.count, button: "开始练习") {
                        study.start(bank, group.title, bank.ordered(group.questionIds), key: .collection(bank.id, group.id))
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text("快速开始").heading()
                    HStack(spacing: 12) {
                        Button { random = true } label: { quick("随机 10 题", "shuffle") }
                            .confirmationDialog("选择科目", isPresented: $random, titleVisibility: .visible) {
                                ForEach(library.banks) { bank in
                                    Button(bank.title) { study.start(bank, "随机练习", bank.randomTen()) }
                                }
                            }
                        NavigationLink { ReviewView(favorites: true) } label: { quick("我的收藏", "bookmark") }
                    }
                }
            }.padding(20)
        }.buttonStyle(.plain).pageStyle()
    }

    private func quick(_ title: String, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: icon).font(.title2).foregroundStyle(Color.brand)
            Text(title).bold()
        }.padding(.vertical, 4).card()
    }

    private func hero(_ bank: Bank, title: String, done: Int, total: Int, button: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(bank.title)
                        Text("/").opacity(0.65)
                        Text(study.recent != nil ? "上次练习" : "推荐")
                    }.font(.subheadline).foregroundStyle(Color.foam)
                    Text(title).font(.title.bold()).accessibilityAddTraits(.isHeader)
                    Text("已完成 \(done) / \(total) 题").font(.subheadline)
                        .monospacedDigit().foregroundStyle(Color.foam)
                }
                Spacer()
                ProgressRing(done: done, total: total)
            }
            Button(action: action) {
                HStack { Text(button); Image(systemName: "arrow.right") }.primaryAction(true)
            }.accessibilityIdentifier("hero-action")
        }
        .foregroundStyle(.white).padding(4).card(.deep)
    }
}

struct SubjectView: View {
    @Environment(Library.self) private var library
    @Environment(Study.self) private var study
    let bankID: String

    var body: some View {
        if let bank = library.banks.first(where: { $0.id == bankID }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    SectionCard(title: "选择题集") {
                        ForEach(bank.collections) { group in
                            row(bank, group.title, bank.ordered(group.questionIds), key: .collection(bank.id, group.id))
                            Divider()
                        }
                        row(bank, "全部题目", bank.questions, key: .all(bank.id)).accessibilityIdentifier("all-questions")
                    }
                    SectionCard(title: "专项练习") {
                        ForEach(bank.topics, id: \.self) { topic in
                            if topic != bank.topics.first { Divider() }
                            row(bank, topic, bank.questions.filter { $0.topic == topic }, key: .topic(bank.id, topic))
                                .accessibilityIdentifier("topic-" + topic)
                        }
                    }
                }.padding(20)
            }
            .navigationTitle(bank.title).navigationBarTitleDisplayMode(.inline)
            .buttonStyle(.plain).pageStyle()
        }
    }

    private func row(_ bank: Bank, _ title: String, _ questions: [Question], key: PracticeKey) -> some View {
        let saved = study.rounds[key]
        return Button {
            if let saved, !saved.completed {
                study.resume(saved)
            } else {
                study.start(bank, title, questions, key: key)
            }
        } label: {
            HStack {
                Text(title).bold()
                Spacer()
                if let saved, !saved.completed {
                    let action = saved.finishedCount == saved.questions.count ? "查看结果" : "继续"
                    Text("\(saved.finishedCount) / \(saved.questions.count) · \(action)")
                        .font(.subheadline.bold()).monospacedDigit().foregroundStyle(Color.brand)
                } else {
                    Text(saved == nil ? "\(questions.count) 题" : "\(questions.count) 题 · 再练").detail()
                }
                Image(systemName: "chevron.right").detail()
            }.frame(minHeight: 44).contentShape(Rectangle())
        }
    }
}

struct ReviewView: View {
    @Environment(Library.self) private var library
    @Environment(Study.self) private var study
    let favorites: Bool
    @State private var subject = ""
    @State private var topic = ""
    @State private var mastered = false

    var body: some View {
        let banks = library.banks.filter { subject.isEmpty || $0.id == subject }
        let topics = Set(banks.flatMap(\.topics)).sorted()
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(favorites ? "我的收藏" : "错题").font(.largeTitle.bold())
                if !favorites {
                    Picker("复习进度", selection: $mastered) {
                        Text("待复习").tag(false)
                        Text("已掌握").tag(true)
                    }.pickerStyle(.segmented)
                    Text("同一道错题在不同轮次连续答对两次，即可标为已掌握。").detail()
                }
                HStack {
                    Picker("科目", selection: $subject) {
                        Text("全部科目").tag("")
                        ForEach(library.banks) { Text($0.title).tag($0.id) }
                    }.filterStyle().onChange(of: subject) { topic = "" }
                    Spacer()
                    Picker("知识点", selection: $topic) {
                        Text("全部知识点").tag("")
                        ForEach(topics, id: \.self) { Text($0).tag($0) }
                    }.filterStyle()
                }
                if banks.allSatisfy({ filtered($0).isEmpty }) {
                    ContentUnavailableView(favorites ? "暂无收藏" : mastered ? "暂无已掌握题目" : "暂无待复习题目",
                                           systemImage: favorites ? "bookmark" : "checkmark.circle",
                                           description: Text(favorites ? "答题时轻点右上角的书签即可收藏。" : mastered ? "连续两轮答对的错题会出现在这里。" : "答错的题目和自评需要再练的翻译会自动加入。"))
                        .foregroundStyle(Color.brand)
                }
                ForEach(banks) { bank in
                    let questions = filtered(bank)
                    if !questions.isEmpty {
                        VStack(alignment: .leading, spacing: 16) {
                            Text(bank.title).heading()
                            Button {
                                study.start(bank, favorites ? "我的收藏" : "错题重练", questions)
                            } label: { Text("练习 \(questions.count) 题").primaryAction() }
                            ForEach(questions) { q in
                                Divider()
                                HStack {
                                    Button { study.start(bank, q.topic, [q]) } label: {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(q.topic).font(.subheadline.bold()).foregroundStyle(Color.brand)
                                            Text(q.prompt).lineLimit(3)
                                        }.frame(maxWidth: .infinity, alignment: .leading)
                                    }.buttonStyle(.plain)
                                    if favorites {
                                        Button { study.toggleFavorite(bank, q) } label: {
                                            Image(systemName: "bookmark.fill").frame(width: 44, height: 44)
                                        }.accessibilityLabel("取消收藏")
                                    } else if mastered {
                                        Button("恢复") { study.restore(bank, q) }.frame(minHeight: 44)
                                    }
                                }
                            }
                        }.card()
                    }
                }
            }.padding(20)
        }.navigationBarTitleDisplayMode(.inline).pageStyle()
    }

    private func filtered(_ bank: Bank) -> [Question] {
        bank.questions.filter { q in
            guard topic.isEmpty || topic == q.topic, let mark = study.progress(bank, q) else { return false }
            if favorites { return mark.favorite }
            return mastered ? mark.missed && !mark.needsReview(q) : mark.needsReview(q)
        }
    }
}
