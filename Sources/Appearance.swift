import Foundation

typealias Object = [String: Any]
struct Fault: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

// A short-lived stdio client of the desktop app's own configuration API.
private final class ConfigClient {
  let task = Process(), input = Pipe(), output = Pipe()
  var pending = Data(), sequence = 0
  init() throws {
    let candidates = ["ChatGPT", "Codex"].flatMap { app in
      ["/Applications", NSHomeDirectory() + "/Applications"].flatMap { parent in
        ["codex-cli/CodexCLI.app/Contents/MacOS/codex", "codex"].map {
          "\(parent)/\(app).app/Contents/Resources/\($0)"
        }
      }
    }
    guard let binary = candidates.first(where: FileManager.default.isExecutableFile(atPath:)) else {
      throw Fault("请先安装 Codex 桌面应用，或者在外观设置中导入 themes 里的主题。")
    }
    task.executableURL = URL(fileURLWithPath: binary)
    task.arguments = ["app-server", "--listen", "stdio://"]
    task.currentDirectoryURL = FileManager.default.temporaryDirectory
    task.standardInput = input
    task.standardOutput = output
    task.standardError = FileHandle.nullDevice
    try task.run()
    DispatchQueue.global().asyncAfter(deadline: .now() + 15) { [weak task] in
      if task?.isRunning == true { task?.terminate() }
    }
    _ = try call(
      "initialize", ["clientInfo": ["name": "tideglass", "title": "Tideglass", "version": "0.1.0"]])
    try send(["method": "initialized"])
  }
  deinit {
    try? input.fileHandleForWriting.close()
    if task.isRunning { task.terminate() }
  }
  func send(_ value: Object) throws {
    var data = try JSONSerialization.data(withJSONObject: value)
    data.append(10)
    try input.fileHandleForWriting.write(contentsOf: data)
  }
  func call(_ method: String, _ params: Object) throws -> Object {
    sequence += 1
    try send(["method": method, "id": sequence, "params": params])
    while true {
      if let end = pending.firstIndex(of: 10) {
        let line = pending.prefix(upTo: end)
        pending.removeSubrange(...end)
        guard let row = try JSONSerialization.jsonObject(with: line) as? Object,
          row["id"] as? Int == sequence
        else { continue }
        guard let result = row["result"] as? Object else {
          throw Fault("Codex 未能完成外观操作。请重新打开 Tideglass 后重试。")
        }
        return result
      }
      let more = output.fileHandleForReading.availableData
      guard !more.isEmpty, pending.count < 20_000_000 else { throw Fault("未收到 Codex 配置响应。") }
      pending.append(more)
    }
  }
}

enum Appearance {
  static let backup = FileManager.default.urls(
    for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(
      "OneMux Tideglass/appearance-v1.json")
  static func palettes() throws -> Object {
    var values = Object()
    for variant in ["light", "dark"] {
      guard let file = Bundle.main.url(forResource: variant, withExtension: "txt"),
        let text = try? String(contentsOf: file, encoding: .utf8),
        text.hasPrefix("codex-theme-v1:"),
        let theme = try JSONSerialization.jsonObject(
          with: Data(text.dropFirst("codex-theme-v1:".count).utf8)) as? Object,
        let palette = theme["theme"], let code = theme["codeThemeId"]
      else { throw Fault("主题文件不完整，请重新下载应用。") }
      values["appearance\(variant.capitalized)ChromeTheme"] = palette
      values["appearance\(variant.capitalized)CodeThemeId"] = code
    }
    return values
  }
  static func update(restore: Bool) throws {
    let fm = FileManager.default
    let defaults = try palettes()
    let api = try ConfigClient()
    let layers = try api.call("config/read", ["includeLayers": true])["layers"] as? [Object] ?? []
    guard let user = layers.first(where: { ($0["name"] as? Object)?["type"] as? String == "user" }),
      let version = user["version"] as? String,
      let path = (user["name"] as? Object)?["file"] as? String
    else { throw Fault("找不到用户级 Codex 配置。请先打开一次 Codex。") }
    let desktop = (user["config"] as? Object)?["desktop"] as? Object ?? [:]
    let current = defaults.mapValues { _ in NSNull() as Any }.merging(
      desktop.filter { defaults[$0.key] != nil }
    ) { _, new in new }
    let old: Object
    if fm.fileExists(atPath: backup.path) {
      guard
        let record = try JSONSerialization.jsonObject(with: Data(contentsOf: backup)) as? Object,
        record["file"] as? String == path, let values = record["values"] as? Object,
        Set(values.keys) == Set(defaults.keys)
      else { throw Fault("原外观备份与当前配置不匹配。") }
      old = values
    } else {
      guard !restore else { throw Fault("这台 Mac 还没有已保存的原外观。") }
      old = current
      try fm.createDirectory(
        at: backup.deletingLastPathComponent(), withIntermediateDirectories: true)
      try JSONSerialization.data(withJSONObject: ["file": path, "values": current]).write(
        to: backup, options: [.atomic])
      try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: backup.path)
    }
    let target = restore ? old : defaults
    let edits: [Object] = target.map {
      ["keyPath": "desktop." + $0.key, "value": $0.value, "mergeStrategy": "replace"]
    }
    let result = try api.call(
      "config/batchWrite",
      ["edits": edits, "filePath": path, "expectedVersion": version, "reloadUserConfig": false])
    guard result["version"] != nil else { throw Fault("Codex 未确认保存。") }
    if restore { try fm.removeItem(at: backup) }
  }
}
