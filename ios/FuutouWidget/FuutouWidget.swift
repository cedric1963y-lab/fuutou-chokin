import AppIntents
import SwiftUI
import WidgetKit

struct EnvelopeEntry: TimelineEntry {
  let date: Date
  let envelopes: [WidgetEnvelope]
  let selectedId: String?
}

struct Provider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> EnvelopeEntry {
    EnvelopeEntry(date: Date(), envelopes: sampleEnvelopes(), selectedId: sampleEnvelopes().first?.id)
  }

  func snapshot(for configuration: ConfigurationAppIntent, in context: Context) async -> EnvelopeEntry {
    let rows = loadWidgetEnvelopes()
    return EnvelopeEntry(date: Date(), envelopes: rows, selectedId: configuration.envelope?.id ?? rows.first?.id)
  }

  func timeline(for configuration: ConfigurationAppIntent, in context: Context) async -> Timeline<EnvelopeEntry> {
    let entry = await snapshot(for: configuration, in: context)
    let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
    return Timeline(entries: [entry], policy: .after(next))
  }
}

struct FuutouWidgetEntryView: View {
  @Environment(\.widgetFamily) var family
  var entry: EnvelopeEntry

  var body: some View {
    Group {
      switch family {
      case .systemSmall:
        smallView
      case .systemMedium:
        gridView(count: 4, columns: 2)
      case .systemLarge:
        gridView(count: 9, columns: 3)
      case .accessoryRectangular:
        LockRectangularView(envelope: pickSmall())
      case .accessoryCircular:
        LockCircularView(envelope: pickSmall())
      case .accessoryInline:
        LockInlineView(envelope: pickSmall())
      default:
        gridView(count: 4, columns: 2)
      }
    }
    .containerBackground(for: .widget) {
      if isAccessory {
        Color.clear
      } else {
        Kraft.paper
      }
    }
    .widgetURL(isAccessory ? envelopeURL(pickSmall().id) : nil)
  }

  private var isAccessory: Bool {
    switch family {
    case .accessoryRectangular, .accessoryCircular, .accessoryInline:
      return true
    default:
      return false
    }
  }

  private var smallView: some View {
    let env = pickSmall()
    return Link(destination: envelopeURL(env.id)) {
      EnvelopeTile(envelope: env, compact: false)
        .padding(10)
    }
  }

  private func gridView(count: Int, columns: Int) -> some View {
    let items = Array(entry.envelopes.prefix(count))
    let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: columns)
    return LazyVGrid(columns: cols, spacing: 8) {
      ForEach(items) { env in
        Link(destination: envelopeURL(env.id)) {
          EnvelopeTile(envelope: env, compact: true)
        }
      }
    }
    .padding(10)
  }

  private func pickSmall() -> WidgetEnvelope {
    if let id = entry.selectedId, let match = entry.envelopes.first(where: { $0.id == id }) {
      return match
    }
    return entry.envelopes.first ?? sampleEnvelopes()[0]
  }
}

struct EnvelopeTile: View {
  let envelope: WidgetEnvelope
  let compact: Bool

  var body: some View {
    let tint = KraftTint(rawValue: envelope.tint)?.color ?? KraftTint.kraft.color
    let over = envelope.left < 0
    let ratio: CGFloat = {
      if envelope.funded <= 0 { return envelope.left > 0 ? 1 : 0 }
      return CGFloat(min(max(Double(envelope.left) / Double(max(envelope.funded, 1)), 0), 1))
    }()

    ZStack(alignment: .bottom) {
      RoundedRectangle(cornerRadius: compact ? 10 : 14, style: .continuous)
        .fill(Kraft.card)
      GeometryReader { geo in
        VStack(spacing: 0) {
          Spacer(minLength: 0)
          Rectangle()
            .fill(tint.opacity(0.45))
            .frame(height: max(geo.size.height * ratio, compact ? 6 : 10))
        }
      }
      .clipShape(RoundedRectangle(cornerRadius: compact ? 10 : 14, style: .continuous))

      // 封筒のふたライン
      VStack {
        Capsule()
          .fill(tint.opacity(0.85))
          .frame(height: compact ? 6 : 10)
          .padding(.horizontal, compact ? 10 : 16)
          .padding(.top, compact ? 6 : 10)
        Spacer()
      }

      RoundedRectangle(cornerRadius: compact ? 10 : 14, style: .continuous)
        .stroke(Kraft.line, lineWidth: 1.2)

      VStack(alignment: .leading, spacing: compact ? 2 : 6) {
        Text(envelope.name)
          .font(.custom("KiwiMaru-Medium", size: compact ? 11 : 15))
          .foregroundStyle(Kraft.ink)
          .lineLimit(1)
        Spacer(minLength: 0)
        Text(envelope.savings ? "たまっている" : (over ? "使いすぎ" : "のこり"))
          .font(.system(size: compact ? 9 : 11, weight: .semibold))
          .foregroundStyle(over ? Kraft.stamp : Kraft.inkSoft)
        Text(envelope.leftLabel)
          .font(.custom("KiwiMaru-Medium", size: compact ? 14 : 22))
          .foregroundStyle(over ? Kraft.stamp : Kraft.ink)
          .minimumScaleFactor(0.6)
          .lineLimit(1)
      }
      .padding(compact ? 8 : 12)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
  }
}

@main
struct FuutouEnvelopesWidget: Widget {
  let kind: String = "FuutouEnvelopesWidget"

  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: ConfigurationAppIntent.self, provider: Provider()) { entry in
      FuutouWidgetEntryView(entry: entry)
    }
    .configurationDisplayName("封筒ののこり")
    .description("封筒ごとの残高をホーム画面とロック画面に表示します。ホーム画面は小・中・大で 1・4・9 枚まで。")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryCircular, .accessoryInline])
  }
}

// MARK: - ロック画面ウィジェット（横長・丸型・1行表示）

func lockStatusLabel(_ env: WidgetEnvelope) -> String {
  env.savings ? "たまっている" : (env.left < 0 ? "使いすぎ" : "のこり")
}

func lockRatio(_ env: WidgetEnvelope) -> Double {
  if env.funded <= 0 { return env.left > 0 ? 1 : 0 }
  return min(max(Double(env.left) / Double(max(env.funded, 1)), 0), 1)
}

/// 丸型用の短い金額表記（例: ¥18,420 → 1.8万、¥122,300 → 12万）
func lockCompactAmount(_ value: Int) -> String {
  let sign = value < 0 ? "-" : ""
  let v = abs(value)
  if v < 10000 { return sign + "¥" + String(v) }
  let man = Double(v) / 10000
  if man < 10 {
    let t = (man * 10).rounded() / 10
    return sign + (t == t.rounded() ? String(Int(t)) : String(format: "%.1f", t)) + "万"
  }
  return sign + String(Int(man.rounded())) + "万"
}

struct LockRectangularView: View {
  let envelope: WidgetEnvelope

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      HStack(spacing: 3) {
        Image(systemName: "envelope.fill")
          .font(.system(size: 10, weight: .semibold))
        Text(envelope.name)
          .font(.system(size: 12, weight: .semibold))
          .lineLimit(1)
        Text(lockStatusLabel(envelope))
          .font(.system(size: 10))
          .lineLimit(1)
      }
      .widgetAccentable()
      Text(envelope.leftLabel)
        .font(.system(size: 18, weight: .bold, design: .rounded))
        .lineLimit(1)
        .minimumScaleFactor(0.6)
      if envelope.savings {
        Text("貯金の封筒")
          .font(.system(size: 10))
          .lineLimit(1)
      } else {
        ProgressView(value: lockRatio(envelope))
          .progressViewStyle(.linear)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

struct LockCircularView: View {
  let envelope: WidgetEnvelope

  var body: some View {
    if envelope.savings {
      ZStack {
        AccessoryWidgetBackground()
        VStack(spacing: 0) {
          Image(systemName: "envelope.fill")
            .font(.system(size: 11, weight: .semibold))
          Text(lockCompactAmount(envelope.left))
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
        }
        .padding(4)
      }
    } else {
      Gauge(value: lockRatio(envelope)) {
        Image(systemName: "envelope.fill")
      } currentValueLabel: {
        Text(lockCompactAmount(envelope.left))
          .font(.system(size: 12, weight: .bold, design: .rounded))
          .lineLimit(1)
          .minimumScaleFactor(0.5)
      }
      .gaugeStyle(.accessoryCircularCapacity)
    }
  }
}

struct LockInlineView: View {
  let envelope: WidgetEnvelope

  var body: some View {
    Text("\(envelope.name) \(lockStatusLabel(envelope)) \(envelope.leftLabel)")
  }
}
