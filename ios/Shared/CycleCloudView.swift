import SwiftUI

/// The cloud sitting in her cycle, as on home: the ring, today's phase and
/// day. Still, since a widget is a picture.
struct CycleCloudRing: View {
    let day: RingDay
    let diameter: CGFloat

    private var line: CGFloat { diameter * 0.075 }

    var body: some View {
        let arcs = day.arcs.map { FlowRing.Arc(start: $0.start, end: $0.end, color: RingColors.flow($0.phase), deep: RingColors.deep($0.phase)) }
        let lit = day.arcs.firstIndex { $0.phase == day.lit }.map { arcs[$0] }
        ZStack {
            FlowRing(colors: arcs.isEmpty ? RingColors.plain : arcs, lifted: lit, diameter: diameter, line: line, still: true)
            if let bead = day.bead {
                let angle = bead * 2 * .pi - .pi / 2
                Circle()
                    .fill(.white)
                    .overlay(Circle().fill(Color(hex: 0xD42E6C)).padding(line * 0.3))
                    .frame(width: line * 1.2, height: line * 1.2)
                    .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
                    .offset(x: cos(angle) * diameter / 2, y: sin(angle) * diameter / 2)
            }
            VStack(spacing: 0) {
                FuzzyCloud(face: FuzzyCloud.Face(rawValue: day.face) ?? .happy)
                    .frame(width: diameter * 0.42)
                Text(day.name)
                    .font(.custom("HelveticaNeue", fixedSize: diameter * 0.135))
                    .tracking(-0.3)
                if let detail = day.detail {
                    Text(detail)
                        .font(.custom("HelveticaNeue", fixedSize: max(diameter * 0.078, 9.5)))
                        .opacity(0.8)
                        .padding(.top, 1)
                }
            }
            .foregroundStyle(CloudPalette.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: diameter * 0.78)
            .offset(y: -diameter * 0.015)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([day.name, day.detail].compactMap { $0 }.joined(separator: ", "))
    }
}

/// The ring widget's small and medium sizes, without WidgetKit so the app
/// can show them too.
struct CycleCloudCard: View {
    let day: RingDay
    let logged: Bool
    var wide = false

    var body: some View {
        GeometryReader { geo in
            let diameter = geo.size.height * 0.80
            if wide {
                HStack(spacing: geo.size.height * 0.1) {
                    CycleCloudRing(day: day, diameter: diameter)
                    side
                }
                .padding(.leading, geo.size.height * 0.1)
                .padding(.trailing, 14)
                .frame(width: geo.size.width, height: geo.size.height)
            } else {
                CycleCloudRing(day: day, diameter: diameter)
                    .frame(width: geo.size.width, height: geo.size.height)
            }
        }
    }

    private var side: some View {
        VStack(alignment: .leading, spacing: 3) {
            if let next = day.next {
                Text("Next period").font(.custom("HelveticaNeue", fixedSize: 12)).opacity(0.75)
                Text(next).font(.custom("HelveticaNeue-Medium", fixedSize: 18)).tracking(-0.3)
                Text("estimated").font(.custom("HelveticaNeue", fixedSize: 12)).opacity(0.75)
            } else if let note = day.note {
                Text(note).font(.custom("HelveticaNeue", fixedSize: 15)).lineLimit(3)
            }
            Link(destination: URL(string: "clutch://log")!) {
                Label(logged ? "Logged" : "Log today", systemImage: logged ? "checkmark" : "plus")
                    .font(.custom("HelveticaNeue-Medium", fixedSize: 13))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .background(LinearGradient(colors: [Color(hex: 0xE8548A), Color(hex: 0xD42E6C)], startPoint: .top, endPoint: .bottom), in: Capsule())
            }
            .padding(.top, 8)
        }
        .foregroundStyle(CloudPalette.ink)
        .minimumScaleFactor(0.75)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
