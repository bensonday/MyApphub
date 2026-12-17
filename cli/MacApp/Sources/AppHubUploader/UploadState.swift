import SwiftUI
import UniformTypeIdentifiers

final class UploadState: ObservableObject {
    @Published var fileURL: URL?
    @Published var useProxy = UserDefaults.standard.object(forKey: "useProxy") as? Bool ?? true {
        didSet { UserDefaults.standard.set(useProxy, forKey: "useProxy") }
    }
    @Published var proxy = UserDefaults.standard.string(forKey: "proxy") ?? "http://127.0.0.1:12334" {
        didSet { UserDefaults.standard.set(proxy, forKey: "proxy") }
    }
    @Published var notes = ""
    @Published var isUploading = false
    @Published var status = "拖入 IPA 或 APK，或点击选择文件"
    @Published var log = ""
    private var process: Process?

    var cliURL: URL {
        // MacApp sits beside bin in this repository.
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("bin/apphub")
    }

    func selectFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "ipa")!, UTType(filenameExtension: "apk")!]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url { accept(url) }
    }

    func accept(_ url: URL) {
        let ext = url.pathExtension.lowercased()
        guard ext == "ipa" || ext == "apk" else {
            status = "请选择 .ipa 或 .apk 文件"
            return
        }
        fileURL = url
        status = "已选择 \(url.lastPathComponent)"
    }

    func upload() {
        guard let fileURL, !isUploading else { return }
        guard FileManager.default.isExecutableFile(atPath: cliURL.path) else {
            status = "找不到 CLI：\(cliURL.path)。请先在 cli 目录运行 make build。"
            return
        }
        if useProxy && URL(string: proxy)?.scheme?.lowercased() != "http" {
            status = "代理地址应以 http:// 开头"
            return
        }

        let task = Process()
        task.executableURL = cliURL
        task.arguments = ["upload", fileURL.path] + (notes.isEmpty ? [] : ["--notes", notes])
        var environment = ProcessInfo.processInfo.environment
        // Finder launches apps with a minimal PATH. Android SDK's apksigner
        // invokes `java` by name, so expose Android Studio's bundled runtime.
        let javaHomes = [
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications/Android Studio.app/Contents/jbr/Contents/Home"),
            URL(fileURLWithPath: "/Applications/Android Studio.app/Contents/jbr/Contents/Home")
        ]
        if let javaHome = javaHomes.first(where: {
            FileManager.default.isExecutableFile(atPath: $0.appendingPathComponent("bin/java").path)
        }) {
            environment["JAVA_HOME"] = javaHome.path
            environment["PATH"] = javaHome.appendingPathComponent("bin").path + ":" + (environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin")
        }
        if useProxy {
            environment["HTTPS_PROXY"] = proxy
            environment["HTTP_PROXY"] = proxy
        } else {
            environment.removeValue(forKey: "HTTPS_PROXY")
            environment.removeValue(forKey: "HTTP_PROXY")
            environment.removeValue(forKey: "https_proxy")
            environment.removeValue(forKey: "http_proxy")
        }
        task.environment = environment
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = pipe
        log = ""
        status = "正在上传…"
        isUploading = true
        process = task
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            let output = String(decoding: data, as: UTF8.self)
            DispatchQueue.main.async {
                guard let self else { return }
                self.log += output
                let latest = self.log.split(whereSeparator: { $0 == "\n" || $0 == "\r" }).last
                if let latest { self.status = String(latest) }
            }
        }
        do {
            try task.run()
        } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            process = nil
            isUploading = false
            status = "启动失败：\(error.localizedDescription)"
            return
        }
        DispatchQueue.global().async { [weak self] in
            task.waitUntilExit()
            DispatchQueue.main.async {
                pipe.fileHandleForReading.readabilityHandler = nil
                guard let self else { return }
                self.process = nil
                self.isUploading = false
                let lines = self.log.split(whereSeparator: { $0 == "\n" || $0 == "\r" })
                let last = lines.last.map(String.init) ?? ""
                self.status = task.terminationStatus == 0 ? (last.isEmpty ? "上传完成" : last) : "上传失败：\(last.isEmpty ? "退出码 \(task.terminationStatus)" : last)"
            }
        }
    }

    func cancel() { process?.terminate() }
}

