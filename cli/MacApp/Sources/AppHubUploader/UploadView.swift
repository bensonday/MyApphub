import SwiftUI
import UniformTypeIdentifiers

private enum Palette {
    static let blue = Color(red: 0.21, green: 0.42, blue: 0.87)
    static let mint = Color(red: 0.21, green: 0.68, blue: 0.60)
}

struct UploadView: View {
    @StateObject private var state = UploadState()
    @State private var isTargeted = false
    @State private var showDetails = false

    private var fileExtension: String { state.fileURL?.pathExtension.uppercased() ?? "" }
    private var fileSize: String {
        guard let path = state.fileURL?.path,
              let size = try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber else { return "" }
        return ByteCountFormatter.string(fromByteCount: size.int64Value, countStyle: .file)
    }
    private var progress: Double? {
        guard let range = state.status.range(of: #"上传进度\s+([0-9.]+)%"#, options: .regularExpression) else { return nil }
        let value = state.status[range].replacingOccurrences(of: "上传进度", with: "")
            .replacingOccurrences(of: "%", with: "").trimmingCharacters(in: .whitespaces)
        return Double(value).map { min(max($0 / 100, 0), 1) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            dropZone.padding(.top, 28)
            fileSummary.padding(.top, 14)
            settings.padding(.top, 25)
            statusArea.padding(.top, 24)
            footer.padding(.top, 22)
        }
        .padding(30)
        .frame(width: 570)
        .background {
            LinearGradient(colors: [Palette.blue.opacity(0.075), Color(nsColor: .windowBackgroundColor)], startPoint: .topLeading, endPoint: .center)
        }
        .onDrop(of: [.fileURL], isTargeted: $isTargeted, perform: handleDrop)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "square.stack.3d.up.fill")
                .font(.system(size: 23, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(LinearGradient(colors: [Palette.blue, Palette.mint], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 14))
                .shadow(color: Palette.blue.opacity(0.22), radius: 10, y: 5)
            VStack(alignment: .leading, spacing: 4) {
                Text("发布安装包").font(.system(size: 23, weight: .bold, design: .rounded))
                Text("拖入文件，确认设置，然后上传到 AppHub")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Text("APPHUB")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(2)
                .foregroundStyle(.secondary)
                .padding(.top, 5)
        }
    }

    private var dropZone: some View {
        VStack(spacing: 11) {
            Image(systemName: state.fileURL == nil ? "arrow.up.doc" : "checkmark.doc.fill")
                .font(.system(size: 29, weight: .light))
                .foregroundStyle(state.fileURL == nil ? Palette.blue : Palette.mint)
                .frame(width: 60, height: 60)
                .background((state.fileURL == nil ? Palette.blue : Palette.mint).opacity(0.10), in: Circle())
            Text(state.fileURL == nil ? "将 IPA 或 APK 拖到这里" : "文件已就绪")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
            Text(state.fileURL == nil ? "支持 iOS 与 Android 安装包" : "可以继续拖入其他文件替换")
                .font(.subheadline).foregroundStyle(.secondary)
            Button("浏览文件…") { state.selectFile() }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 208)
        .background(isTargeted ? Palette.blue.opacity(0.10) : Color(nsColor: .controlBackgroundColor).opacity(0.72), in: RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(Palette.blue.opacity(isTargeted ? 0.65 : 0.25), style: StrokeStyle(lineWidth: isTargeted ? 2 : 1.5, dash: [7, 6]))
        }
        .contentShape(RoundedRectangle(cornerRadius: 18))
        .onTapGesture { if !state.isUploading { state.selectFile() } }
    }

    @ViewBuilder private var fileSummary: some View {
        if let url = state.fileURL {
            HStack(spacing: 12) {
                Text(fileExtension)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.blue)
                    .frame(width: 42, height: 34)
                    .background(Palette.blue.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text(url.lastPathComponent).font(.subheadline.weight(.semibold)).lineLimit(1).truncationMode(.middle)
                    Text(fileSize).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.mint)
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("上传设置").font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 7) {
                Text("版本说明").font(.subheadline.weight(.medium))
                TextField("可选，例如：修复登录问题", text: $state.notes)
                    .textFieldStyle(.roundedBorder)
            }
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "network.badge.shield.half.filled")
                    .foregroundStyle(Palette.blue)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text("网络代理").font(.subheadline.weight(.medium))
                    Text(state.useProxy ? state.proxy : "直连上传")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Toggle("使用代理", isOn: $state.useProxy).labelsHidden()
            }
            .padding(13)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            if state.useProxy {
                TextField("代理地址", text: $state.proxy)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.subheadline, design: .monospaced))
                    .padding(.leading, 34)
            }
        }
    }

    private var statusArea: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle().fill(state.isUploading ? Palette.blue : Palette.mint).frame(width: 7, height: 7)
                Text(state.status).font(.subheadline).lineLimit(2).textSelection(.enabled)
                Spacer()
                if state.isUploading { ProgressView().controlSize(.small) }
            }
            if state.isUploading, let progress {
                ProgressView(value: progress).tint(Palette.blue)
            }
            if !state.log.isEmpty {
                DisclosureGroup("查看详细输出", isExpanded: $showDetails) {
                    ScrollView {
                        Text(state.log)
                            .font(.system(size: 11, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(height: 110)
                    .padding(10)
                    .background(Color.black.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                }
                .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var footer: some View {
        HStack {
            Text("使用本机 cli/bin/apphub 上传")
                .font(.caption).foregroundStyle(.tertiary)
            Spacer()
            if state.isUploading {
                Button("取消上传") { state.cancel() }
                    .buttonStyle(.bordered)
            }
            Button {
                state.upload()
            } label: {
                Label(state.isUploading ? "上传中" : "开始上传", systemImage: "arrow.up.right")
                    .frame(minWidth: 116)
            }
            .buttonStyle(.borderedProminent)
            .tint(Palette.blue)
            .controlSize(.large)
            .disabled(state.fileURL == nil || state.isUploading)
            .keyboardShortcut(.return, modifiers: .command)
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            if let url { DispatchQueue.main.async { state.accept(url) } }
        }
        return true
    }
}
