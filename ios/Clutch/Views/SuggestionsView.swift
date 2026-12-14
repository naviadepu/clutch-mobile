import SwiftUI

/// "What might help" on the cycle page: up to three ideas, each a picture,
/// a few words and the reason. Anything worth a doctor comes first, on its
/// own, so it never reads as just another tip.
struct SuggestionsPanel: View {
    let engine: CycleEngine
    let date: Date
    let onLog: () -> Void

    @State private var feedback = SuggestionStore.load()
    @State private var open: Suggestion?

    var body: some View {
        let picker = SuggestionEngine(engine: engine, date: date, feedback: feedback)
        let ideas = picker.suggestions()

        VStack(spacing: 12) {
            ForEach(picker.careNotes()) { CareNoteCard(note: $0) }

            GlassPanel {
                Text("What might help today")
                    .font(CycleType.strong(17))
                    .foregroundStyle(Color.cardInk)
                    .accessibilityAddTraits(.isHeader)
                ForEach(ideas) { idea in
                    Button { open = idea } label: { row(idea) }.buttonStyle(.plain)
                }
                if !picker.knowsToday {
                    Button(action: onLog) {
                        Text("Log how you feel for ideas that fit today")
                            .font(CycleType.text(15))
                            .foregroundStyle(Color.rose)
                            .multilineTextAlignment(.leading)
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else if ideas.isEmpty {
                    Text("Nothing to fix today. Enjoy it.")
                        .font(CycleType.text(15))
                        .foregroundStyle(Color.cardInk)
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: ideas.map(\.id))
        .onReceive(NotificationCenter.default.publisher(for: .clutchHistoryChanged)) { _ in feedback = SuggestionStore.load() }
        .sheet(item: $open, onDismiss: { feedback = SuggestionStore.load() }) { SuggestionSheet(idea: $0, date: date) }
    }

    private func row(_ idea: Suggestion) -> some View {
        HStack(spacing: 14) {
            GlowDisc(symbol: idea.symbol, palette: idea.kind.palette, size: 50, photo: idea.helper == .heatingPad ? "heating-pad-bear" : nil)
            VStack(alignment: .leading, spacing: 3) {
                Text(idea.title).font(CycleType.strong(16)).foregroundStyle(Color.cardInk)
                Text(idea.why).font(CycleType.text(13)).foregroundStyle(Color.cardSoft)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.cardSoft)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

private struct CareNoteCard: View {
    let note: CareNote

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "stethoscope")
                .font(.system(size: 18))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Color.rose, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(note.title).font(CycleType.strong(16))
                Text(note.detail).font(CycleType.text(14)).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 18) {
                    if let phone = note.phone, let url = URL(string: "tel:\(phone)") {
                        Link("Call \(phone)", destination: url)
                    }
                    if let source = note.source {
                        Link("From \(source.publisher)", destination: source.url)
                    }
                }
                .font(CycleType.strong(14))
                .foregroundStyle(Color.rose)
                .padding(.top, 2)
            }
            .foregroundStyle(Color.cardInk)
            Spacer(minLength: 0)
        }
        .padding(16)
        .glass(RoundedRectangle(cornerRadius: 26, style: .continuous), milk: 0.7)
        .overlay { RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Color.rose.opacity(0.6), lineWidth: 1.5) }
        .accessibilityElement(children: .contain)
    }
}

/// One idea: why it's here, a little more, where it's from, and what she
/// thought of it.
struct SuggestionSheet: View {
    let idea: Suggestion
    let date: Date

    @Environment(\.dismiss) private var dismiss
    @State private var helped = false
    @State private var breathing = false
    @State private var findingPads = false

    var body: some View {
        ZStack {
            GlowBackdrop().ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    picture.padding(.top, 44)
                    VStack(spacing: 8) {
                        Text(idea.title)
                            .font(CycleType.title(28))
                            .tracking(-0.6)
                        Text(idea.why)
                            .font(CycleType.text(15))
                            .foregroundStyle(Color.cardSoft)
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                    GlassPanel {
                        Text(idea.detail)
                            .font(CycleType.text(17))
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                        action
                        if let source = idea.source {
                            Link(destination: source.url) {
                                Label("\(source.publisher): \(source.title)", systemImage: "book")
                                    .font(CycleType.text(13))
                                    .multilineTextAlignment(.leading)
                            }
                            .foregroundStyle(Color.rose)
                        }
                    }

                    HStack(spacing: 10) {
                        Button {
                            SuggestionStore.toggleHelpful(idea, on: date)
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { helped.toggle() }
                            PeriodEditor.changed()
                        } label: {
                            answer("This helped", helped ? "heart.fill" : "heart", on: helped)
                        }
                        .accessibilityAddTraits(helped ? .isSelected : [])
                        Button {
                            SuggestionStore.hide(idea, on: date)
                            UndoCenter.shared.show("Hidden for a month", symbol: "eye.slash") {
                                SuggestionStore.unhide(idea)
                                PeriodEditor.changed()
                            }
                            dismiss()
                        } label: {
                            answer("Not for me", "hand.thumbsdown", on: false)
                        }
                        .accessibilityHint("Hides this idea for a month")
                    }
                    .buttonStyle(.plain)

                    Text("General wellness ideas, not medical advice.")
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
        .sheet(isPresented: $findingPads) { RequestView() }
        .onAppear { helped = SuggestionStore.isHelpful(idea, on: date) }
    }

    @ViewBuilder
    private var picture: some View {
        if idea.helper == .heatingPad {
            HStack(spacing: 2) {
                Image("heating-pad-bear").resizable().scaledToFit().frame(height: 150).rotationEffect(.degrees(-4))
                Image("heating-pad-blue").resizable().scaledToFit().frame(height: 142).rotationEffect(.degrees(7))
            }
            .shadow(color: Color.cardInk.opacity(0.2), radius: 12, y: 8)
            .accessibilityHidden(true)
        } else {
            GlowDisc(symbol: idea.symbol, palette: idea.kind.palette, on: true, size: 92)
        }
    }

    @ViewBuilder
    private var action: some View {
        switch idea.action {
        case .breathe:
            if breathing {
                BreathingCircle(seconds: 60) { breathing = false }
            } else {
                actionButton("Breathe for a minute", "wind") { breathing = true }
            }
        case .freePads:
            actionButton("Free pads near you", "map") { findingPads = true }
        case nil:
            EmptyView()
        }
    }

    private func actionButton(_ title: String, _ symbol: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Label(title, systemImage: symbol)
                .font(CycleType.strong(16))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .roseGlow(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func answer(_ title: String, _ symbol: String, on: Bool) -> some View {
        Label(title, systemImage: symbol)
            .font(CycleType.strong(15))
            .foregroundStyle(on ? Color.rose : Color.cardInk)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .glass(Capsule(), milk: on ? 0.8 : 0.45, lifted: false)
            .overlay { if on { Capsule().strokeBorder(Color.rose, lineWidth: 1.5) } }
    }
}

extension Suggestion.Kind {
    var palette: GlowPalette {
        switch self {
        case .comfort: .rose
        case .move: .aqua
        case .eat: .amber
        case .rest: .dusk
        case .plan: .violet
        }
    }
}

extension Suggestion {
    var symbol: String {
        if id.hasPrefix("again-"), let helper { return LogIcon.helper(helper) }
        return switch id {
        case "warmth": "bathtub"
        case "settle": "leaf"
        case "gentle-walk": "figure.walk"
        case "workout": "figure.run"
        case "water-meals": "waterbottle"
        case "smaller-meals", "steady-meals": "fork.knife"
        case "wind-down": "moon.zzz"
        case "breathe": "wind"
        case "pack": "bag"
        case "lighten": "calendar"
        default: "sparkles"
        }
    }
}
