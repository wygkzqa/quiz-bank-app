import AVFoundation
import SwiftUI

struct PracticeView: View {
    @Environment(Study.self) private var study
    @Environment(Library.self) private var library
    @State private var revealed = false
    @State private var optionWords: [Substring] = []

    var body: some View {
        if let round = study.round {
            let bank = library.banks.first { $0.id == round.bank.id } ?? round.bank
            VStack(spacing: 0) {
                if let q = round.current {
                    ProgressView(value: Double(round.index + 1), total: Double(round.questions.count))
                        .scaleEffect(x: 1, y: 1.5)
                        .animation(.easeOut(duration: 0.2), value: round.index)
                        .padding(.horizontal, 20).padding(.vertical, 12)
                    if let passage = round.bank.passages.first(where: { $0.id == q.passageId }) {
                        PassageView(passage: passage, glossary: bank.glossary)
                            .id(passage.id)
                            .padding(.horizontal, 20)
                    }
                    questions(round, q, bank)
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
                        .accessibilityHint("显示正确答案和解析，本题不计分")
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
            .sheet(isPresented: Binding(get: { !optionWords.isEmpty }, set: { if !$0 { optionWords = [] } })) {
                Definitions(words: optionWords, glossary: bank.glossary ?? [:])
            }
            .environment(\.phonetics, bank.phonetics ?? [:])
        }
    }

    private func questions(_ round: Round, _ q: Question, _ bank: Bank) -> some View {
        let notes = bank.annotated(q)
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
                    WordText(text: q.prompt, glossary: bank.glossary).font(.body.bold()).lineSpacing(4)
                    if let code = q.code {
                        ScrollView(.horizontal) {
                            Text(highlightedCode(code)).font(.system(.body, design: .monospaced)).foregroundStyle(Color.foam).lineSpacing(5)
                                .fixedSize().textSelection(.enabled)
                        }.card(.codeBackground)
                    }
                    if q.kind == .selfCheck, let reference = notes.reference {
                        if revealed || selected != nil {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("参考译文").bold().foregroundStyle(Color.brand)
                                Text(reference)
                                explanation(notes, glossary: bank.glossary)
                            }.card()
                        } else {
                            Button { revealed = true } label: { Text("看参考译文").primaryAction() }
                        }
                    }
                    if q.kind != .selfCheck || revealed || selected != nil {
                        VStack(spacing: 8) {
                            ForEach(Array(q.choices.enumerated()), id: \.element.id) { index, option in
                                optionRow(q, option, index, selected, round.hasFeedback, bank.glossary)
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
                                if q.kind == .choice {
                                    WordText(text: q.choices[index].text, glossary: bank.glossary).bold()
                                }
                                if let translation = notes.translation {
                                    Label("整句翻译", systemImage: "character.bubble").font(.subheadline.bold()).foregroundStyle(Color.brand)
                                    Text(translation).lineSpacing(4)
                                }
                                explanation(notes, glossary: bank.glossary)
                            }
                            Text(q.source).detail()
                        }.card().id("feedback")
                    }
                }.padding(20)
            }
            .onChange(of: round.hasFeedback) {
                if round.hasFeedback { withAnimation { proxy.scrollTo("feedback", anchor: .top) } }
            }
        }
    }

    @ViewBuilder
    private func explanation(_ q: Question, glossary: [String: String]?) -> some View {
        if let text = q.explanation {
            Divider()
            Label("解题思路", systemImage: "lightbulb").font(.subheadline.bold()).foregroundStyle(Color.brand)
            if let evidence = q.evidence {
                VStack(alignment: .leading, spacing: 4) {
                    WordText(text: "原文「" + evidence + "」", glossary: glossary).lineSpacing(3)
                    if let translation = q.evidenceTranslation { Text(translation).detail() }
                }.font(.subheadline)
            }
            Text(text).lineSpacing(4)
        }
        if let tip = q.tip {
            VStack(alignment: .leading, spacing: 6) {
                Label("速记技巧", systemImage: "bolt").font(.subheadline.bold())
                Text(tip).lineSpacing(3)
            }.foregroundStyle(Color.deep).card(.foam)
        }
        if let pitfall = q.pitfall {
            Label("易错提醒", systemImage: "exclamationmark.triangle")
                .font(.subheadline.bold()).foregroundStyle(Color(rgb: 0x994800))
            Text(pitfall).lineSpacing(3)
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

    @ViewBuilder
    private func optionRow(_ q: Question, _ option: Question.Option, _ index: Int, _ selected: String?, _ hasFeedback: Bool, _ glossary: [String: String]?) -> some View {
        let selfCheck = q.kind == .selfCheck
        let correct = hasFeedback && !selfCheck && option.id == q.correctID
        let highlighted = correct || (selfCheck && option.id == selected)
        let wrong = !selfCheck && !correct && option.id == selected
        let tint: Color = highlighted ? .brand : wrong ? .wrong : .ink
        let shape = RoundedRectangle(cornerRadius: 16)
        let row = HStack(spacing: 12) {
            if !selfCheck {
                Text(letter(index)).font(.subheadline.bold())
                    .foregroundStyle(highlighted || wrong ? Color.white : .ink)
                    .frame(width: 32, height: 32)
                    .background(highlighted || wrong ? tint : Color.page, in: Circle())
            }
            WordText(text: option.text, glossary: hasFeedback ? glossary : nil).multilineTextAlignment(.leading).fontWeight(highlighted || wrong ? .bold : .regular)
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
        if hasFeedback {
            row
        } else if q.kind == .choice, let glossary, option.text.contains(where: \.isLetter) {
            let showWords = {
                optionWords = wordRanges(in: option.text, glossary: glossary).map { option.text[$0] }
            }
            row
                .gesture(LongPressGesture().exclusively(before: TapGesture()).onEnded { gesture in
                    switch gesture {
                    case .first: showWords()
                    case .second: study.answer(option.id)
                    }
                })
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("option-\(index)")
                .accessibilityAction { study.answer(option.id) }
                .accessibilityAction(named: "查看单词释义", showWords)
        } else {
            Button { study.answer(option.id) } label: { row }
                .accessibilityIdentifier("option-\(index)")
                .buttonStyle(.plain)
        }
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
                    Button { study.start(bank, round.title, repeatQuestions, key: round.key) } label: { Text("再来一轮").primaryAction(!mistakes.isEmpty) }
                }
                Button("结束练习") { study.presenting = false }.frame(maxWidth: .infinity, minHeight: 44)
            }.padding(20)
        }
    }
}

private struct PassageView: View {
    let passage: Bank.Passage
    let glossary: [String: String]?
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
                WordText(text: passage.text, glossary: glossary).lineSpacing(4).frame(maxWidth: .infinity, alignment: .leading)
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

private extension EnvironmentValues {
    @Entry var phonetics: [String: String] = [:]
}

private struct Definitions: View {
    let words: [Substring]
    let glossary: [String: String]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.phonetics) private var phonetics
    @State private var speaker = WordSpeaker()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("单词释义", systemImage: "book").foregroundStyle(Color.brand).bold()
                Spacer()
                Button("完成") { dismiss() }.frame(minHeight: 44)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(words.indices, id: \.self) { index in
                        let word = String(words[index])
                        if index > 0 { Divider() }
                        let ipa = pronunciation(of: words[index], phonetics: phonetics)
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(word).font(words.count == 1 ? .title.bold() : .headline)
                                if let ipa {
                                    Text("美  /\(ipa)/").font(.body).foregroundStyle(Color.note)
                                }
                            }
                            Spacer(minLength: 0)
                            let playing = speaker.playing == index
                            Button { speaker.pronounce(word, ipa: ipa, index: index) } label: {
                                Image(systemName: playing ? "waveform" : "speaker.wave.2.fill")
                                    .font(.title3).foregroundStyle(playing ? Color.white : Color.brand)
                                    .frame(width: 44, height: 44)
                                    .background(playing ? Color.brand : Color.foam, in: Circle())
                            }
                            .accessibilityLabel("朗读 \(word)")
                            .accessibilityValue(playing ? "正在朗读" : "")
                            .accessibilityIdentifier("pronounce-\(index)")
                        }
                        Text(glossary[word.lowercased()] ?? "").font(.title3)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(20).foregroundStyle(Color.ink)
        .presentationDetents(words.count == 1 ? [.height(244), .medium, .large] : [.medium, .large])
        .presentationDragIndicator(.visible)
        .onDisappear { speaker.stop() }
        .alert("暂时无法朗读", isPresented: $speaker.failed) {
            Button("好") {}
        } message: {
            Text("请检查音频输出和系统的美式英语语音。")
        }
    }
}

@MainActor @Observable
private final class WordSpeaker: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private let session = AVAudioSession.sharedInstance()
    private let voice = AVSpeechSynthesisVoice.speechVoices()
        .filter { $0.language == "en-US" && $0.quality != .default }
        .max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "en-US")
    private var current: ObjectIdentifier?
    private var requestedIndex = 0
    private(set) var playing: Int?
    var failed = false

    func pronounce(_ word: String, ipa: String?, index: Int) {
        guard let voice else {
            failed = true
            return
        }
        do {
            try session.setCategory(.playback, mode: .default, options: .mixWithOthers)
            try session.setActive(true)
        } catch {
            failed = true
            return
        }
        let utterance: AVSpeechUtterance
        if let hint = speechHint(for: word, ipa: ipa) {
            let text = NSAttributedString(string: word, attributes: [
                NSAttributedString.Key(AVSpeechSynthesisIPANotationAttribute): hint
            ])
            utterance = AVSpeechUtterance(attributedString: text)
        } else {
            utterance = AVSpeechUtterance(string: word)
        }
        utterance.voice = voice
        current = ObjectIdentifier(utterance)
        requestedIndex = index
        playing = nil
        synthesizer.delegate = self
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        synthesizer.speak(utterance)
    }

    func stop() {
        guard current != nil else { return }
        current = nil
        playing = nil
        synthesizer.stopSpeaking(at: .immediate)
        try? session.setActive(false)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in
            if id == current { playing = requestedIndex }
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        finished(ObjectIdentifier(utterance))
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        finished(ObjectIdentifier(utterance))
    }

    private nonisolated func finished(_ id: ObjectIdentifier) {
        Task { @MainActor in
            if id == current { stop() }
        }
    }
}

private func wordRanges(in text: String, glossary: [String: String]) -> [Range<String.Index>] {
    var ranges: [Range<String.Index>] = []
    for match in text.ranges(of: #/[a-zA-Z]+(?:[-—][a-zA-Z]+)*(?:'[a-zA-Z]+|[0-9]+)?/#) {
        if glossary[text[match].lowercased()] != nil {
            ranges.append(match)
        } else {
            for part in text[match].ranges(of: #/[a-zA-Z]+(?:'[a-zA-Z]+)?/#) where glossary[text[part].lowercased()] != nil {
                ranges.append(part)
            }
        }
    }
    return ranges
}

private struct WordText: View {
    let text: String
    let glossary: [String: String]?
    @State private var selection: Selection?

    private struct Selection: Identifiable {
        let id: Int
        let word: Substring
    }

    var body: some View {
        if let glossary {
            let ranges = wordRanges(in: text, glossary: glossary)
            Text(linkedWords(ranges)).tint(.ink)
                .environment(\.openURL, OpenURLAction { url in
                    guard url.scheme == "quizword", let index = Int(url.lastPathComponent),
                          ranges.indices.contains(index) else { return .discarded }
                    selection = Selection(id: index, word: text[ranges[index]])
                    return .handled
                })
                .sheet(item: $selection) { item in
                    Definitions(words: [item.word], glossary: glossary)
                }
        } else {
            Text(text)
        }
    }

    private func linkedWords(_ ranges: [Range<String.Index>]) -> AttributedString {
        var result = AttributedString(text)
        for (index, match) in ranges.enumerated() {
            guard let range = Range(match, in: result) else { continue }
            result[range].link = URL(string: "quizword://lookup/\(index)")
            result[range].underlineStyle = .none
            if selection?.id == index {
                result[range].backgroundColor = .gold
                result[range].foregroundColor = .deep
            }
        }
        return result
    }
}
