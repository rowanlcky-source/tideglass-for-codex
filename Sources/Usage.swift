import Foundation

struct Tokens: Equatable {
  let input, cache, output, reasoning, total: Int
  init?(_ raw: Object?) {
    guard let raw, let input = raw["input_tokens"] as? Int,
      let output = raw["output_tokens"] as? Int, input >= 0, output >= 0
    else { return nil }
    self.input = input
    self.output = output
    cache = raw["cached_input_tokens"] as? Int ?? 0
    reasoning = raw["reasoning_output_tokens"] as? Int ?? 0
    total = raw["total_tokens"] as? Int ?? input + output
  }
}
struct Sample: Equatable {
  let time: String, capacity: Int, turn: Tokens, session: Tokens
  var remaining: Double? { capacity > 0 ? max(0, 1 - Double(turn.input) / Double(capacity)) : nil }
  init?(_ line: Data.SubSequence) {
    guard line.range(of: Self.marker) != nil,
      let row = (try? JSONSerialization.jsonObject(with: line)) as? Object,
      row["type"] as? String == "event_msg", let payload = row["payload"] as? Object,
      payload["type"] as? String == "token_count",
      let info = payload["info"] as? Object, let turn = Tokens(info["last_token_usage"] as? Object),
      let session = Tokens(info["total_token_usage"] as? Object)
    else { return nil }
    self.turn = turn
    self.session = session
    time = row["timestamp"] as? String ?? ""
    capacity = info["model_context_window"] as? Int ?? 0
  }
  static let marker = Data("\"token_count\"".utf8)
}

// Results only contain usage numbers, a timestamp and the final part of a session ID.
final class UsageReader {
  private let root: URL
  private var file: URL?, offset: UInt64 = 0, pending = Data(), samples: [Sample] = []
  private var nextScan = Date.distantPast, skipFragment = false
  init(root: URL) { self.root = root }
  func read() -> (String, [Sample]) {
    if Date() >= nextScan {
      let keys: [URLResourceKey] = [
        .contentModificationDateKey, .isRegularFileKey, .isSymbolicLinkKey,
      ]
      let files = FileManager.default.enumerator(
        at: root, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
      var best: (URL, Date)?
      while let url = files?.nextObject() as? URL {
        guard url.pathExtension == "jsonl", url.lastPathComponent.hasPrefix("rollout-"),
          let info = try? url.resourceValues(forKeys: Set(keys)), info.isRegularFile == true,
          info.isSymbolicLink != true, let date = info.contentModificationDate
        else { continue }
        if date > (best?.1 ?? .distantPast) { best = (url, date) }
      }
      if best?.0 != file {
        file = best?.0
        offset = 0
        samples = []
        pending = Data()
        skipFragment = false
      }
      nextScan = Date().addingTimeInterval(4)
    }
    guard let file else { return ("", []) }
    let label = String(file.deletingPathExtension().lastPathComponent.suffix(8))
    guard let handle = try? FileHandle(forReadingFrom: file) else {
      nextScan = .distantPast
      return (label, [])
    }
    defer { try? handle.close() }
    do {
      let size = try handle.seekToEnd()
      if size < offset {
        offset = 0
        pending = Data()
        samples = []
        skipFragment = false
      }
      if offset == 0 || size - offset > 8_388_608 {
        offset = size > 8_388_608 ? size - 8_388_608 : 0
        skipFragment = offset > 0
        pending = Data()
      }
      if size > offset {
        try handle.seek(toOffset: offset)
        let data = try handle.read(upToCount: Int(size - offset)) ?? Data()
        offset += UInt64(data.count)
        pending.append(data)
        while let end = pending.firstIndex(of: 10) {
          if !skipFragment, let sample = Sample(pending[..<end]), samples.last != sample {
            samples.append(sample)
          }
          skipFragment = false
          pending.removeSubrange(...end)
        }
        if pending.count > 1_048_576 {
          pending.removeAll()
          skipFragment = true
        }
        samples = Array(samples.suffix(32))
      }
    } catch {
      nextScan = .distantPast
      return (label, [])
    }
    return (label, samples)
  }
}
