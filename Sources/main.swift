import AppKit
import SwiftUI

let args = CommandLine.arguments
if args.contains("--apply-theme") || args.contains("--restore-theme") {
  do {
    try Appearance.update(restore: args.contains("--restore-theme"))
    print("OK")
    exit(0)
  } catch {
    fputs("\(error.localizedDescription)\n", stderr)
    exit(1)
  }
}
let root =
  ProcessInfo.processInfo.environment["CODEX_HOME"].map { URL(fileURLWithPath: $0) }
  ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
let meter = Meter(root: root.appendingPathComponent("sessions"))
let app = NSApplication.shared
if let index = args.firstIndex(of: "--render-demo"), args.count > index + 2 {
  let dark = args[index + 1] == "dark"
  for (i, x) in [
    18452, 22380, 26000, 34600, 31760, 38560, 42000, 48192, 44000, 52700, 58000, 64000, 68000,
    60000, 72300, 78656,
  ].enumerated() {
    let usage = [
      "input_tokens": x, "cached_input_tokens": x * 3 / 4, "output_tokens": 5480,
      "reasoning_output_tokens": 2890, "total_tokens": x + 5480,
    ]
    let record: Object = [
      "type": "event_msg", "timestamp": "2026-11-01T03:12:10Z",
      "payload": [
        "type": "token_count",
        "info": [
          "model_context_window": 200000, "last_token_usage": usage,
          "total_token_usage": usage.mapValues { $0 * (i + 1) },
        ],
      ],
    ]
    if let sample = Sample(try! JSONSerialization.data(withJSONObject: record)[...]) {
      meter.samples.append(sample)
    }
  }
  meter.sessionID = "demo"
  MainActor.assumeIsolated {
    let view = Panel(meter: meter).environment(\.colorScheme, dark ? .dark : .light)
    let renderer = ImageRenderer(content: view)
    renderer.scale = 2
    guard let image = renderer.nsImage, let data = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: data),
      let png = rep.representation(using: .png, properties: [:])
    else { exit(1) }
    try! png.write(to: URL(fileURLWithPath: args[index + 2]))
    exit(0)
  }
}
final class Delegate: NSObject, NSApplicationDelegate {
  var window: NSWindow!
  func applicationDidFinishLaunching(_ notification: Notification) {
    window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 324, height: 450),
      styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered,
      defer: false)
    window.title = "潮汐 Tideglass"
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.isMovableByWindowBackground = true
    window.level = .floating
    window.isReleasedWhenClosed = false
    let hosting = NSHostingController(
      rootView: Panel(meter: meter).padding(.top, 22).background(
        Color(nsColor: .windowBackgroundColor)))
    hosting.sizingOptions = [.preferredContentSize]
    window.contentViewController = hosting
    if !window.setFrameUsingName("TideglassPanel") {
      let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1200, height: 850)
      window.setFrameTopLeftPoint(NSPoint(x: screen.maxX - 344, y: screen.maxY - 48))
    }
    window.setFrameAutosaveName("TideglassPanel")
    window.makeKeyAndOrderFront(nil)
    meter.start()
    NSApp.activate(ignoringOtherApps: true)
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
