import BackCore
import BackIPC
import SwiftUI

// Optical variant for the 18-point menu bar. AppKit supplies the foreground color.
@MainActor
private let menuGlyph: NSImage? = {
    let svg = "<svg xmlns='http://www.w3.org/2000/svg' width='18' height='18' viewBox='9 9 82 82'><path fill='none' stroke='black' stroke-width='7' stroke-linecap='round' stroke-linejoin='round' d='M20 38 50 21 80 38 50 55Z M32 45 20 52 50 69 80 52 68 45 M32 59 20 66 50 83 80 66 68 59'/></svg>"
    let image = NSImage(data: Data(svg.utf8))
    image?.isTemplate = true
    image?.accessibilityDescription = "Backstage"
    return image
}()

@main
struct BackstageApp: App {
    @NSApplicationDelegateAdaptor(LaunchObserver.self) private var launchObserver
    private var portal: Portal { launchObserver.portal }
    var body: some Scene {
        Window("Backstage", id: "portal") {
            ContentView(portal: portal)
                .task {
                    guard CommandLine.arguments.contains("--check-ipc") else { return }
                    let login = LoginSettings.description(LoginItem().status)
                    FileHandle.standardOutput.write(Data("LOGIN_STATUS \(login)\n".utf8))
                    if Updates.configured {
                        FileHandle.standardOutput.write(Data("SPARKLE_CONFIGURED\n".utf8))
                    } else if !Updates.controller.updater.sessionInProgress {
                        FileHandle.standardOutput.write(Data("SPARKLE_IDLE\n".utf8))
                    }
                    var sample = Preferences()
                    sample.shortcuts[1] = sample.shortcuts[0]
                    if let data = try? sample.encoded(), await checkShortcuts(data) == sample.conflicts {
                        FileHandle.standardOutput.write(Data("IPC_OK\n".utf8))
                    }
                }
                .frame(minWidth: 800, minHeight: 600)
        }
        .defaultSize(width: 984, height: 704)
        MenuBarExtra {
            SuiteMenu(portal: portal)
        } label: {
            if let icon = menuGlyph {
                Image(nsImage: icon).renderingMode(.template).accessibilityLabel("Backstage")
            } else {
                Image(systemName: "square.3.layers.3d").accessibilityLabel("Backstage")
            }
        }
        Settings {
            PreferencesView(portal: portal)
        }
    }
}
