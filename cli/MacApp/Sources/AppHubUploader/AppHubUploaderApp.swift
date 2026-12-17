import SwiftUI
import UniformTypeIdentifiers

@main
struct AppHubUploaderApp: App {
    var body: some Scene {
        WindowGroup("AppHub 上传") { UploadView() }
            .windowResizability(.contentSize)
    }
}

