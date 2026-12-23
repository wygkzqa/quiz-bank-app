import SwiftUI

extension Color {
    init(rgb: Int) {
        self.init(red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
    }
    static let page = Color(rgb: 0xF4F6F5)
    static let ink = Color(rgb: 0x172F31)
    static let note = Color(rgb: 0x566D70)
    static let brand = Color(rgb: 0x08796D)
    static let deep = Color(rgb: 0x065F56)
    static let foam = Color(rgb: 0xE2F4ED)
    static let gold = Color(rgb: 0xFFD078)
    static let wrong = Color(rgb: 0xB63F2B)
    static let codeBackground = Color(rgb: 0x183A3C)
    static let keyword = Color(rgb: 0x87E5CD)
    static let blush = Color(rgb: 0xFFF0ED)
}

extension View {
    func card(_ color: Color = .white) -> some View {
        padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(color, in: RoundedRectangle(cornerRadius: 20))
    }

    func pageStyle() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.page.ignoresSafeArea())
            .foregroundStyle(Color.ink)
    }

    func primaryAction(_ pale: Bool = false) -> some View {
        font(.body.bold())
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(pale ? Color.deep : .white)
            .background(pale ? Color.foam : .brand, in: Capsule())
            .contentShape(Capsule())
    }

    func heading() -> some View {
        font(.title3.bold()).accessibilityAddTraits(.isHeader)
    }

    func filterStyle() -> some View {
        font(.subheadline.bold())
            .frame(minHeight: 44)
            .padding(.horizontal, 4)
            .background(.white, in: Capsule())
    }

    func detail() -> some View { font(.subheadline).foregroundStyle(Color.note) }
}

struct SubjectIcon: View {
    let bank: Bank
    var body: some View {
        Image(systemName: bank.id == "c" ? "chevron.left.forwardslash.chevron.right" : bank.id == "english3" ? "character.book.closed" : "book")
            .font(.title2)
            .foregroundStyle(bank.id == "c" ? Color(rgb: 0xAF5900) : .brand)
            .frame(width: 48, height: 48)
            .background(bank.id == "c" ? Color(rgb: 0xFFF1DB) : .foam, in: RoundedRectangle(cornerRadius: 16))
            .accessibilityHidden(true)
    }
}

struct ProgressRing: View {
    let done: Int
    let total: Int

    var body: some View {
        let ratio = Double(done) / Double(max(total, 1))
        ZStack {
            Circle().stroke(.white.opacity(0.2), lineWidth: 6)
            Circle().trim(from: 0, to: ratio).stroke(Color.gold, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(ratio, format: .percent.precision(.fractionLength(0)))
                .font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit().minimumScaleFactor(0.6)
        }
        .frame(width: 76, height: 76)
    }
}

struct SectionCard<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).heading()
            VStack(spacing: 12, content: content).padding(.vertical, 4).card()
        }
    }
}
