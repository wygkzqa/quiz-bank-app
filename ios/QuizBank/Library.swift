import SwiftUI

struct LibraryView: View {
    @Environment(Library.self) private var library

    var body: some View {
        @Bindable var library = library
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text("题库更新").font(.largeTitle.bold())
                    Spacer()
                    Button { Task { await library.update(manual: true) } } label: {
                        HStack(spacing: 8) {
                            if library.busy { ProgressView() } else { Image(systemName: "arrow.clockwise") }
                            Text(library.busy ? "正在检查" : "检查并更新")
                        }
                        .font(.subheadline.bold())
                        .padding(.horizontal, 16).frame(minHeight: 44)
                        .background(.white, in: Capsule())
                    }.disabled(library.busy)
                }
                VStack(spacing: 16) {
                    HStack(spacing: 12) {
                        Image(systemName: "point.3.connected.trianglepath.dotted")
                            .font(.title2).foregroundStyle(Color.brand)
                            .frame(width: 48, height: 48)
                            .background(Color.foam, in: RoundedRectangle(cornerRadius: 16))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("GitHub 仓库").bold()
                            Text(library.repository).detail()
                        }
                        Spacer()
                    }
                    Divider()
                    HStack {
                        Text("上次成功检查").detail()
                        Spacer()
                        if let checked = library.checked {
                            Text(checked.formatted(date: .abbreviated, time: .shortened)).font(.subheadline.bold())
                        } else { Text("尚未检查").detail() }
                    }
                }.card()
                SectionCard(title: "本机题库") {
                    ForEach(library.banks) { bank in
                        if bank.id != library.banks.first?.id { Divider() }
                        HStack(spacing: 12) {
                            SubjectIcon(bank: bank)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(bank.title).bold()
                                Text("\(bank.questions.count) 题 · v\(bank.version)").detail()
                            }
                            Spacer()
                            Text(library.checked == nil || library.failure != nil || !library.failed.isEmpty ? "可离线" : "已是最新").detail()
                        }
                    }
                }
                Text("练习记录、错题和收藏仅保存在本机。题库更新后，本轮练习仍使用原来的版本。").detail()
                Toggle("自动更新题库", isOn: $library.automatic).bold().card()
                    .onChange(of: library.automatic) { if library.automatic { Task { await library.update() } } }
                if let failure = library.failure { Text(failure).foregroundStyle(Color.wrong) }
                ForEach(library.failed) { item in
                    HStack {
                        Text("\(item.title) v\(item.version) 下载或校验失败").foregroundStyle(Color.wrong)
                        Spacer()
                        Button("重试") { Task { await library.update(manual: true, retry: item) } }
                            .disabled(library.busy)
                    }.card()
                }
            }.padding(20)
        }.pageStyle()
    }
}
