import AppKit
import SwiftUI

extension Color {
  fileprivate init(rgb: UInt32) {
    self.init(
      .sRGB, red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
      blue: Double(rgb & 255) / 255)
  }
}
private struct Palette {
  let night: Bool
  var paper: Color { Color(rgb: night ? 0x16282C : 0xF4F3EB) }
  var panel: Color { Color(rgb: night ? 0x1F3538 : 0xFCFBF5) }
  var ink: Color { Color(rgb: night ? 0xD9E5DF : 0x233C3A) }
  var muted: Color { Color(rgb: night ? 0xAAC1BE : 0x4F6966) }
  var jade: Color { Color(rgb: night ? 0x85CBB4 : 0x176D64) }
  var sand: Color { Color(rgb: night ? 0xE0B990 : 0x88532E) }
}
private func quantity(_ value: Int) -> String {
  if value < 1000 { return "\(value)" }
  let scale = value < 1_000_000 ? 1_000.0 : 1_000_000.0
  return String(format: "%.1f%@", Double(value) / scale, scale == 1000 ? "K" : "M")
}
final class Meter: ObservableObject {
  @Published var samples: [Sample] = []
  @Published var sessionID = ""
  @Published var note = ""
  @Published var busy = false
  @Published var floating = true {
    didSet { NSApp.windows.first?.level = floating ? .floating : .normal }
  }
  let reader: UsageReader
  private let queue = DispatchQueue(label: "tideglass.samples", qos: .utility)
  private var timer: DispatchSourceTimer?
  init(root: URL) { reader = UsageReader(root: root) }
  func start() {
    let timer = DispatchSource.makeTimerSource(queue: queue)
    self.timer = timer
    timer.schedule(deadline: .now(), repeating: 1, leeway: .milliseconds(100))
    timer.setEventHandler { [weak self] in
      guard let self else { return }
      let (id, rows) = self.reader.read()
      DispatchQueue.main.async {
        if self.samples != rows { self.samples = rows }
        if self.sessionID != id { self.sessionID = id }
      }
    }
    timer.resume()
  }
  func theme(restore: Bool) {
    guard !busy else { return }
    busy = true
    DispatchQueue.global(qos: .userInitiated).async {
      let message: String
      do {
        try Appearance.update(restore: restore)
        message = restore ? "已恢复原外观。重新打开 Codex 后生效。" : "主题已应用。重新打开 Codex 后生效。"
      } catch { message = error.localizedDescription }
      DispatchQueue.main.async {
        self.note = message
        self.busy = false
      }
    }
  }
}
struct Panel: View {
  @ObservedObject var meter: Meter
  @Environment(\.colorScheme) private var scheme
  @State private var cumulative = false
  @State private var showOptions = false
  private var p: Palette { Palette(night: scheme == .dark) }
  private var current: Sample? { meter.samples.last }
  private var usage: Tokens? { cumulative ? current?.session : current?.turn }
  private var freshness: String {
    guard let time = current?.time else { return "等待首笔用量" }
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    guard let date = f.date(from: time) ?? ISO8601DateFormatter().date(from: time) else {
      return "已记录"
    }
    return date.formatted(date: .omitted, time: .standard)
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(spacing: 8) {
        Image(systemName: "water.waves").font(.system(size: 20, weight: .semibold)).foregroundColor(
          p.jade)
        Text("Tideglass").font(.system(size: 19, weight: .medium, design: .serif))
        Spacer()
        Button {
          showOptions.toggle()
        } label: {
          Image(systemName: "ellipsis.circle").font(.system(size: 17)).padding(3)
        }.buttonStyle(.plain).accessibilityLabel("外观与窗口设置").popover(isPresented: $showOptions) {
          VStack(alignment: .leading, spacing: 14) {
            Toggle("窗口置顶", isOn: $meter.floating)
            Button("还原原来的外观") {
              showOptions = false
              meter.theme(restore: true)
            }.disabled(meter.busy)
            Divider()
            Button("退出 Tideglass") { NSApp.terminate(nil) }
          }.padding(16)
        }
      }
      VStack(alignment: .leading, spacing: 7) {
        HStack {
          Text("上下文余量").font(.system(size: 12, weight: .semibold))
          Spacer()
          Text(current.map { quantity($0.turn.input) + " / " + quantity($0.capacity) } ?? "—").font(
            .system(size: 10, design: .monospaced)
          ).foregroundColor(p.muted)
        }
        HStack(alignment: .bottom, spacing: 4) {
          Text(current?.remaining.map { String(format: "%.1f", $0 * 100) } ?? "—").font(
            .system(size: 42, weight: .medium, design: .rounded)
          ).monospacedDigit()
          if current?.remaining != nil {
            Text("%").font(.system(size: 17, weight: .medium)).padding(.bottom, 5)
          }
          Spacer()
        }.foregroundColor(p.jade)
        GeometryReader { geo in
          ZStack(alignment: .leading) {
            Capsule().fill(p.jade.opacity(0.15))
            Capsule().fill(p.jade).frame(width: geo.size.width * (current?.remaining ?? 0))
          }
        }.frame(height: 5)
        HStack {
          Text("最近用量趋势")
          Spacer()
          Text("\(meter.samples.count) 个采样")
        }.font(.system(size: 10)).foregroundColor(p.muted).padding(.top, 5)
        Canvas { context, size in
          let points = meter.samples.compactMap(\.remaining)
          guard !points.isEmpty else { return }
          var curve = Path()
          var baseline = Path()
          let mid = size.height / 2
          baseline.move(to: .init(x: 0, y: mid))
          baseline.addLine(to: .init(x: size.width, y: mid))
          context.stroke(
            baseline, with: .color(p.muted.opacity(0.35)),
            style: StrokeStyle(lineWidth: 0.7, dash: [2, 4]))
          let xy = points.enumerated().map { i, val in
            CGPoint(
              x: points.count == 1
                ? size.width - 3 : 3 + (size.width - 6) * CGFloat(i) / CGFloat(points.count - 1),
              y: 2 + (size.height - 4) * val)
          }
          if let first = xy.first { curve.move(to: first) }
          for point in xy.dropFirst() { curve.addLine(to: point) }
          context.stroke(
            curve, with: .color(p.jade),
            style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
          if let last = xy.last {
            context.fill(
              Path(ellipseIn: CGRect(x: last.x - 2.5, y: last.y - 2.5, width: 5, height: 5)),
              with: .color(p.jade))
          }
        }.frame(height: 29).accessibilityLabel("最近 \(meter.samples.count) 次上下文占用，纵轴零到百分之百")
      }.padding(14).background(RoundedRectangle(cornerRadius: 12).fill(p.panel))
      HStack {
        Text("Token 分布").font(.system(size: 13, weight: .semibold))
        Spacer()
        HStack(spacing: 2) {
          scopeButton("本次请求", false)
          scopeButton("会话累计", true)
        }.padding(2).background(RoundedRectangle(cornerRadius: 6).fill(p.muted.opacity(0.10)))
      }
      VStack(spacing: 9) {
        row("输入", usage?.input, child: false, output: false)
        row("其中缓存命中", usage?.cache, child: true, output: false)
        row("输出", usage?.output, child: false, output: true)
        row("其中推理", usage?.reasoning, child: true, output: true)
      }
      Divider()
      HStack {
        VStack(alignment: .leading, spacing: 3) {
          Text(meter.sessionID.isEmpty ? "等待 Codex 会话" : "最近活跃 · \(meter.sessionID)")
          Text("更新  \(freshness)")
        }.font(.system(size: 10)).foregroundColor(p.muted)
        Spacer()
        Button(meter.busy ? "正在保存…" : "应用主题") { meter.theme(restore: false) }.disabled(meter.busy)
          .controlSize(.small)
      }
      if !meter.note.isEmpty {
        Text(meter.note).foregroundColor(p.muted).font(.caption).fixedSize(
          horizontal: false, vertical: true)
      }
    }.padding(17).frame(width: 324).background(p.paper).foregroundColor(p.ink).tint(p.jade)
  }
  private func scopeButton(_ text: String, _ value: Bool) -> some View {
    Button {
      cumulative = value
    } label: {
      Text(text).font(.system(size: 10, weight: .medium)).foregroundColor(
        cumulative == value ? p.jade : p.muted
      ).padding(.horizontal, 7).padding(.vertical, 4).background(
        RoundedRectangle(cornerRadius: 4).fill(cumulative == value ? p.panel : .clear))
    }.buttonStyle(.plain).accessibilityAddTraits(cumulative == value ? .isSelected : [])
  }
  private func row(_ name: String, _ number: Int?, child: Bool, output: Bool) -> some View {
    HStack(spacing: 6) {
      if child { Text("└").foregroundColor(p.muted) }
      Text(name).foregroundColor(child ? p.muted : p.ink)
      Spacer()
      GeometryReader { g in
        ZStack(alignment: .leading) {
          Capsule().fill(p.muted.opacity(0.13))
          Capsule().fill((output ? p.sand : p.jade).opacity(child ? 0.65 : 1)).frame(
            width: g.size.width * min(1, Double(number ?? 0) / Double(max(1, usage?.total ?? 1))))
        }
      }.frame(width: 56, height: 3)
      Text(number.map(quantity) ?? "—").monospacedDigit().frame(width: 45, alignment: .trailing)
    }.font(.system(size: child ? 11 : 12, weight: child ? .regular : .medium)).padding(
      .leading, child ? 5 : 0)
  }
}
