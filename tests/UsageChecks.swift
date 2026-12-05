import Foundation

typealias Object = [String: Any]

@main struct UsageChecks {
  static func main() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let file = root.appendingPathComponent("rollout-test-12345678.jsonl")
    let emptyReader = UsageReader(root: root)
    precondition(emptyReader.read().1.isEmpty)
    let usage = [
      "input_tokens": 75, "cached_input_tokens": 20, "output_tokens": 25,
      "reasoning_output_tokens": 3, "total_tokens": 100,
    ]
    let row: Object = [
      "type": "event_msg", "timestamp": "2026-11-01T11:12:13Z",
      "payload": [
        "type": "token_count",
        "info": [
          "model_context_window": 200, "last_token_usage": usage, "total_token_usage": usage,
        ],
      ],
    ]
    var data = try JSONSerialization.data(withJSONObject: row)
    data.append(10)
    let split = data.count / 2
    try data.prefix(split).write(to: file)
    let reader = UsageReader(root: root)
    precondition(reader.read().1.isEmpty)
    let handle = try FileHandle(forWritingTo: file)
    _ = try handle.seekToEnd()
    try handle.write(contentsOf: data.suffix(from: split))
    try handle.close()
    let (id, rows) = reader.read()
    precondition(
      id == "12345678" && rows.count == 1 && rows[0].remaining == 0.625
        && rows[0].session.reasoning == 3)
    precondition(reader.read().1 == rows)
    try Data("{}\n".utf8).write(to: file)
    precondition(reader.read().1.isEmpty)
    print(
      "Usage checks passed: empty, partial line, append, deduplication, truncation, nested counts, remaining capacity."
    )
  }
}
