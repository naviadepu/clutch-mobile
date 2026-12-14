import SwiftUI

/// "Why might it be late?" from the cycle page: possible reasons, when to
/// see someone, and a way to add a period that came but wasn't logged.
struct LateSheet: View {
    let engine: CycleEngine
    let date: Date
    let onAddPeriod: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            GlowBackdrop().ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    FuzzyCloud(face: .soft).frame(width: 110).padding(.top, 36)
                    VStack(spacing: 8) {
                        Text("Why might it be late?")
                            .font(CycleType.title(30))
                            .tracking(-0.7)
                            .accessibilityAddTraits(.isHeader)
                        Text("Most of the time it's nothing to worry about.")
                            .font(CycleType.text(15))
                    }
                    .multilineTextAlignment(.center)

                    GlassPanel {
                        ForEach(engine.lateReasons(on: date)) { row($0) }
                    }

                    Button {
                        dismiss()
                        onAddPeriod()
                    } label: {
                        Label("It came, add the day", systemImage: "calendar.badge.plus")
                            .font(CycleType.strong(16))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .roseGlow(Capsule())
                    }
                    .buttonStyle(.plain)

                    GlassPanel {
                        Text("See a doctor if").font(CycleType.strong(16))
                        Text("You've missed 3 periods in a row, your periods have become irregular, or you also have changes like weight gain or loss, tiredness, or new facial hair.")
                            .font(CycleType.text(15))
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                        ForEach([Source.latePeriods, .pregnancyTest], id: \.title) { source in
                            Link(destination: source.url) {
                                Label("\(source.publisher): \(source.title)", systemImage: "book").font(CycleType.text(13))
                            }
                            .foregroundStyle(Color.rose)
                        }
                    }

                    Text("Possible reasons, not a diagnosis.")
                        .font(CycleType.text(12))
                        .foregroundStyle(Color.cardSoft)
                }
                .foregroundStyle(Color.cardInk)
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
        .overlay(alignment: .topTrailing) {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.cardInk)
                    .frame(width: 40, height: 40)
                    .glass(Circle(), milk: 0.5)
            }
            .buttonStyle(.plain)
            .padding(16)
            .accessibilityLabel("Close")
        }
        .presentationDetents([.large])
    }

    private func row(_ reason: LateReason) -> some View {
        HStack(spacing: 14) {
            GlowDisc(symbol: reason.symbol, palette: palette(reason), size: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text(reason.title).font(CycleType.strong(16))
                Text(reason.detail).font(CycleType.text(13)).foregroundStyle(Color.cardSoft)
                if reason.isHers {
                    Text("From your logs").font(CycleType.strong(12)).foregroundStyle(Color.rose)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func palette(_ reason: LateReason) -> GlowPalette {
        switch reason.id {
        case "estimate": .violet
        case "stress": .aqua
        case "pregnancy": .rose
        case "body": .amber
        default: .dusk
        }
    }
}
