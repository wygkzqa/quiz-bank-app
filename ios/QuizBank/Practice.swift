import SwiftUI

struct PracticeView: View {
    @Environment(Study.self) private var study
    @Environment(Library.self) private var library
    @State private var revealed = false

    var body: some View {
        if let round = study.round {
            VStack(spacing: 0) {
                if let q = round.current {
                    ProgressView(value: Double(round.index + 1), total: Double(round.questions.count))
                        .scaleEffect(x: 1, y: 1.5)
                        .animation(.easeOut(duration: 0.2), value: round.index)
                        .padding(.horizontal, 20).padding(.vertical, 12)
                    if let passage = round.bank.passages.first(where: { $0.id == q.passageId }) {
                        PassageView(passage: passage)
                            .id(passage.id)
                            .padding(.horizontal, 20)
                    }
                    questions(round, q)
                        .id(q.id)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                let favorite = study.progress(round.bank, q)?.favorite == true
                                Button { study.toggleFavorite(round.bank, q) } label: {
                                    Image(systemName: favorite ? "bookmark.fill" : "bookmark")
                                }
                                .accessibilityLabel(favorite ? "取消收藏" : "收藏")
                                .accessibilityIdentifier("favorite")
                            }
                        }
                    if round.hasFeedback {
                        Button {
                            revealed = false
                            study.advance()
                        } label: {
                            HStack {
                                Text(round.index + 1 == round.questions.count ? "查看结果" : "下一题")
                                Image(systemName: "arrow.right")
                            }.primaryAction()
                        }.accessibilityIdentifier("next").padding(.horizontal, 20).padding(.vertical, 8)
                    } else if q.kind != .selfCheck {
                        Button { study.revealAnswer() } label: {
                            Label("查看答案", systemImage: "eye").primaryAction(true)
                        }
                        .accessibilityHint("显示正确答案和已有解析，本题不计分")
                        .padding(.horizontal, 20).padding(.vertical, 8)
                    }
                } else {
                    summary(round)
                }
            }
            .navigationTitle(round.bank.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { study.presenting = false } label: {
                        Image(systemName: "chevron.left")
                    }.accessibilityLabel("返回").accessibilityIdentifier("exit")
                }
            }
            .pageStyle()
        }
    }

    private func questions(_ round: Round, _ q: Question) -> some View {
        let selected = round.answers[q.id]
        let type = q.kind == .choice ? "单选题" : q.kind == .judge ? "判断题" : "翻译自评"
        return ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("\(type)  ·  \(q.topic)").font(.subheadline.bold()).foregroundStyle(Color.brand)
                        Spacer()
                        Text("\(round.index + 1) / \(round.questions.count)").monospacedDigit().detail()
                    }
                    Text(q.prompt).font(.body.bold()).lineSpacing(4)
                    if let code = q.code {
                        ScrollView(.horizontal) {
                            Text(highlightedCode(code)).font(.system(.body, design: .monospaced)).foregroundStyle(Color.foam).lineSpacing(5)
                                .fixedSize().textSelection(.enabled)
                        }.card(.codeBackground)
                    }
                    if q.kind == .selfCheck, let reference = q.reference {
                        if revealed || selected != nil {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("参考译文").bold().foregroundStyle(Color.brand)
                                Text(reference)
                            }.card()
                        } else {
                            Button { revealed = true } label: { Text("看参考译文").primaryAction() }
                        }
                    }
                    if q.kind != .selfCheck || revealed || selected != nil {
                        VStack(spacing: 8) {
                            ForEach(Array(q.choices.enumerated()), id: \.element.id) { index, option in
                                optionRow(q, option, index, selected, round.hasFeedback)
                            }
                        }
                    }
                    if round.hasFeedback {
                        VStack(alignment: .leading, spacing: 12) {
                            if q.kind == .selfCheck {
                                Text(selected == q.correctID ? "自评掌握" : "已加入错题").bold().foregroundStyle(Color.brand)
                            } else if let index = q.choices.firstIndex(where: { $0.id == q.correctID }) {
                                let result = selected == nil ? "查看答案，不计分" : selected == q.correctID ? "回答正确" : "已加入错题"
                                Text("正确答案 \(letter(index))  ·  \(result)")
                                    .bold().foregroundStyle(Color.brand)
                                if selected == nil { Text(q.choices[index].text) }
                            }
                            if let explanation = q.explanation { Text(explanation).lineSpacing(4) }
                            Text(q.source).detail()
                        }.card().id("feedback")
                    }
                }.padding(20)
            }
            .onChange(of: round.hasFeedback) {
                if round.hasFeedback { withAnimation { proxy.scrollTo("feedback", anchor: .bottom) } }
            }
        }
    }

    private func highlightedCode(_ code: String) -> AttributedString {
        var result = AttributedString(code)
        let keywords = #/\b(int|char|float|double|void|if|else|while|for|do|switch|case|break|return|continue|const|struct)\b/#
        for match in code.ranges(of: keywords) {
            if let range = Range(match, in: result) { result[range].foregroundColor = .keyword }
        }
        return result
    }

    private func letter(_ index: Int) -> String {
        index < 26 ? String(UnicodeScalar(65 + index)!) : "\(index + 1)"
    }

    private func optionRow(_ q: Question, _ option: Question.Option, _ index: Int, _ selected: String?, _ hasFeedback: Bool) -> some View {
        let selfCheck = q.kind == .selfCheck
        let correct = hasFeedback && !selfCheck && option.id == q.correctID
        let highlighted = correct || (selfCheck && option.id == selected)
        let wrong = !selfCheck && !correct && option.id == selected
        let tint: Color = highlighted ? .brand : wrong ? .wrong : .ink
        let shape = RoundedRectangle(cornerRadius: 16)
        return Button { study.answer(option.id) } label: {
            HStack(spacing: 12) {
                if !selfCheck {
                    Text(letter(index)).font(.subheadline.bold())
                        .foregroundStyle(highlighted || wrong ? Color.white : .ink)
                        .frame(width: 32, height: 32)
                        .background(highlighted || wrong ? tint : Color.page, in: Circle())
                }
                Text(option.text).multilineTextAlignment(.leading).fontWeight(highlighted || wrong ? .bold : .regular)
                Spacer(minLength: 0)
                if highlighted || wrong {
                    Image(systemName: wrong ? "xmark" : "checkmark")
                        .accessibilityLabel(wrong ? "错选" : selfCheck ? "已选" : "正确答案")
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .frame(minHeight: 52)
            .foregroundStyle(tint)
            .background(highlighted ? Color.foam : wrong ? .blush : .white, in: shape)
            .overlay(shape.stroke(highlighted || wrong ? tint : .clear))
            .contentShape(shape)
        }
        .accessibilityIdentifier("option-\(index)")
        .buttonStyle(.plain)
        .allowsHitTesting(!hasFeedback)
    }

    private func summary(_ round: Round) -> some View {
        let objective = round.questions.filter { $0.kind != .selfCheck && round.answers[$0.id] != nil }
        let correct = objective.filter { round.answers[$0.id] == $0.correctID }.count
        let translations = round.questions.filter { $0.kind == .selfCheck }
        let mastered = translations.filter { round.answers[$0.id] == $0.correctID }.count
        let bank = library.banks.first { $0.id == round.bank.id } ?? round.bank
        let mistakes = bank.ordered(round.mistakes.map(\.id))
        let repeatQuestions = bank.ordered(round.questions.map(\.id))
        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("本轮完成").font(.largeTitle.bold())
                VStack(alignment: .leading, spacing: 16) {
                    Text(round.title).heading()
                    if !objective.isEmpty {
                        HStack {
                            Text("客观题答对 \(correct) / \(objective.count) 题")
                            Spacer()
                            ProgressRing(done: correct, total: objective.count)
                        }
                    }
                    if !translations.isEmpty { Text("翻译自评掌握 \(mastered) / \(translations.count) 题") }
                    if let viewed = round.revealedIDs { Text("查看答案 \(viewed.count) 题 · 不计分") }
                    Text("本轮错题 \(round.mistakes.count) 道")
                    let review = repeatQuestions.filter { study.progress(bank, $0)?.needsReview($0) == true }
                    Text("仍待复习 \(review.count) 道")
                }.foregroundStyle(.white).card(.deep)
                if !mistakes.isEmpty {
                    Button { study.start(bank, "只练错题", mistakes) } label: { Text("只练错题").primaryAction() }
                }
                if !repeatQuestions.isEmpty {
                    Button { study.start(bank, round.title, repeatQuestions) } label: { Text("再来一轮").primaryAction(!mistakes.isEmpty) }
                }
                Button("结束练习") { study.presenting = false }.frame(maxWidth: .infinity, minHeight: 44)
            }.padding(20)
        }
    }
}

private struct PassageView: View {
    let passage: Bank.Passage
    @State private var expanded = false
    @State private var page = 0

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Text("阅读原文").bold()
                Spacer()
                if #available(iOS 18, *) {
                    Button { page -= 1 } label: {
                        Image(systemName: "arrow.up").frame(width: 44, height: 44)
                    }.accessibilityLabel("上一屏原文")
                    Button { page += 1 } label: {
                        Image(systemName: "arrow.down").frame(width: 44, height: 44)
                    }.accessibilityLabel("下一屏原文")
                }
                Button { expanded.toggle() } label: {
                    HStack(spacing: 4) {
                        Text(expanded ? "收起" : "展开")
                        Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    }.frame(minHeight: 44)
                }
            }
            let text = ScrollView {
                Text(passage.text).lineSpacing(4).frame(maxWidth: .infinity, alignment: .leading)
            }.accessibilityIdentifier("passage")
            if #available(iOS 18, *) {
                text.modifier(PassagePaging(page: page))
            } else {
                text
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 12)
        .background(.white, in: RoundedRectangle(cornerRadius: 16))
        .frame(maxHeight: expanded ? 360 : 176)
    }
}

@available(iOS 18, *)
private struct PassagePaging: ViewModifier {
    let page: Int
    @State private var position = ScrollPosition(edge: .top)
    @State private var offset: CGFloat = 0
    @State private var step: CGFloat = 0

    func body(content: Content) -> some View {
        content.scrollPosition($position)
            .onScrollGeometryChange(for: CGRect.self) { $0.visibleRect } action: { _, rect in
                offset = rect.minY
                step = max(1, rect.height - 28)
            }
            .onChange(of: page) { before, after in
                withAnimation { position.scrollTo(y: max(0, offset + (after > before ? step : -step))) }
            }
    }
}
