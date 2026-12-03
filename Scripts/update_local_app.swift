import AppKit
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 4 else { fputs("usage: update_local_app target staged backup\n", stderr); exit(1) }
let target = URL(fileURLWithPath: arguments[1]).standardizedFileURL
let staged = URL(fileURLWithPath: arguments[2]).standardizedFileURL
let backup = URL(fileURLWithPath: arguments[3]).standardizedFileURL
let manager = FileManager.default

do {
    guard manager.fileExists(atPath: staged.appendingPathComponent("Contents/MacOS/PoetryDesktop").path),
          !manager.fileExists(atPath: backup.path) else {
        throw NSError(domain: "PoetryUpdate", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing staged app or backup already exists"])
    }
    let apps = NSRunningApplication.runningApplications(withBundleIdentifier: "local.poetry.desktop")
        .filter { $0.bundleURL?.standardizedFileURL == target }
    for app in apps {
        guard app.terminate() else {
            throw NSError(domain: "PoetryUpdate", code: 2, userInfo: [NSLocalizedDescriptionKey: "App did not accept graceful termination"])
        }
    }
    let deadline = Date().addingTimeInterval(8)
    while apps.contains(where: { !$0.isTerminated }) && Date() < deadline {
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    }
    guard apps.allSatisfy({ $0.isTerminated }) else {
        throw NSError(domain: "PoetryUpdate", code: 3, userInfo: [NSLocalizedDescriptionKey: "App is still running; no files replaced"])
    }
    try manager.createDirectory(at: backup.deletingLastPathComponent(), withIntermediateDirectories: true)
    if manager.fileExists(atPath: target.path) { try manager.moveItem(at: target, to: backup) }
    do { try manager.copyItem(at: staged, to: target) }
    catch {
        if !manager.fileExists(atPath: target.path), manager.fileExists(atPath: backup.path) {
            try? manager.moveItem(at: backup, to: target)
        }
        throw error
    }
    print("Updated local app; previous build retained at \(backup.path)")
} catch { fputs("\(error.localizedDescription)\n", stderr); exit(1) }
