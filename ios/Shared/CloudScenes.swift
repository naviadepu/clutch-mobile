import SwiftUI

/// One whole scene, edge to edge: the cloud and her pup, busy with
/// something. Everything sits on a square stage; the room or sky runs to
/// the edges. In a wide widget the stage moves right, leaving room for words.
struct MascotSceneView: View {
    let scene: MascotScene
    var hasFlower = false
    var sparkle = false
    /// Keep the left side clear for words.
    var leavesRoomForWords = false
    /// Something else sits in the top corner.
    var hidesCorner = false

    /// Rooms with a window to see the hour through.
    private var hasWindow: Bool { !hidesCorner && [.breakfast, .dinner, .study, .cuddle, .sleep, .hotWaterNap, .waiting].contains(scene) }
    private var night: Bool { scene.sky == .night }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let side = min(w, h)
            let x = leavesRoomForWords ? w - side / 2 - side * 0.04 : w / 2
            ZStack {
                backdrop(CGSize(width: w, height: h))
                stage(side)
                    .frame(width: side, height: side)
                    .position(x: x, y: h - side / 2)
            }
        }
        .clipped()
        .accessibilityElement()
        .accessibilityLabel(scene.line)
    }

    // MARK: Where she is

    private func backdrop(_ size: CGSize) -> some View {
        let w = size.width, h = size.height
        return ZStack(alignment: .bottom) {
            switch scene {
            case .walk, .picnic, .fetch, .drizzle:
                LinearGradient(colors: scene == .drizzle ? [Color(hex: 0xB4C0DA), Color(hex: 0xDDE3F0)] : CloudPalette.sky(scene.sky), startPoint: .top, endPoint: .bottom)
                Ellipse().fill(Color(hex: scene == .drizzle ? 0xAFC2A6 : 0xC3D39A).opacity(0.8)).frame(width: w * 1.5, height: h * 0.62).offset(x: w * 0.35, y: h * 0.26)
                Ellipse().fill(LinearGradient(colors: scene == .drizzle ? [Color(hex: 0x9DB595), Color(hex: 0x7E997C)] : [Color(hex: 0xB4C97E), Color(hex: 0x8FA65B)], startPoint: .top, endPoint: .bottom))
                    .frame(width: w * 1.8, height: h * 0.62).offset(y: h * 0.33)
                if scene == .drizzle { rain }
            case .guitar:
                // The beach at sunset.
                LinearGradient(colors: [Color(hex: 0xFFB3A7), Color(hex: 0xFFDDB0)], startPoint: .top, endPoint: .bottom)
                Circle().fill(Color(hex: 0xFFEFB8)).frame(width: h * 0.34).position(x: w * 0.62, y: h * 0.52)
                LinearGradient(colors: [Color(hex: 0x8FC4DC), Color(hex: 0xA9DCE0)], startPoint: .top, endPoint: .bottom).frame(height: h * 0.47)
                ForEach(0..<3, id: \.self) { i in
                    Capsule().fill(.white.opacity(0.6)).frame(width: w * [0.16, 0.10, 0.13][i], height: max(1.2, h * 0.010))
                        .position(x: w * [0.60, 0.12, 0.92][i], y: h * [0.58, 0.60, 0.63][i])
                }
                Ellipse().fill(LinearGradient(colors: [Color(hex: 0xFFE7C0), Color(hex: 0xF3CE9C)], startPoint: .top, endPoint: .bottom))
                    .frame(width: w * 1.9, height: h * 0.72).offset(y: h * 0.37)
            case .journal:
                // A balcony under the stars.
                LinearGradient(colors: [Color(hex: 0x2E2A57), Color(hex: 0x6E5A93)], startPoint: .top, endPoint: .bottom)
                stars
                Rectangle().fill(LinearGradient(colors: [Color(hex: 0xA77F73), Color(hex: 0x8A6660)], startPoint: .top, endPoint: .bottom)).frame(height: h * 0.20)
                railing(size)
                fairyLights(size, color: Color(hex: 0xFFDE8A), at: 0.30)
            case .gaming:
                LinearGradient(colors: [Color(hex: 0x6D55B5), Color(hex: 0xA26BC0)], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Color(hex: 0xFF8FC7).opacity(0.65), .clear], center: .init(x: 0.5, y: 0.75), startRadius: 0, endRadius: max(w, h) * 0.6)
                Rectangle().fill(LinearGradient(colors: [Color(hex: 0x57429A), Color(hex: 0x463583)], startPoint: .top, endPoint: .bottom)).frame(height: h * 0.18)
            default:
                LinearGradient(colors: wall, startPoint: .top, endPoint: .bottom)
                Rectangle().fill(LinearGradient(colors: night ? [Color(hex: 0x6A5C86), Color(hex: 0x56496F)] : [Color(hex: 0xF0CFC4), Color(hex: 0xE4B9AC)], startPoint: .top, endPoint: .bottom))
                    .frame(height: h * 0.2)
                if night {
                    // Lamplight.
                    RadialGradient(colors: [Color(hex: 0xFFD9A0).opacity(0.5), .clear], center: .init(x: 0.5, y: 0.6), startRadius: 0, endRadius: w * 0.6)
                }
                if scene == .study { cafe(size) }
            }
        }
        .frame(width: w, height: h)
    }

    private var wall: [Color] {
        switch scene {
        case .bath: [Color(hex: 0xD8F0F2), Color(hex: 0xBFE3EA)]
        case .skincare: [Color(hex: 0xFFE3EC), Color(hex: 0xFFC9DB)]
        case .study: [Color(hex: 0xF4F0DF), Color(hex: 0xE8E3C6)]
        case .cozyTea: [Color(hex: 0xFFE9D6), Color(hex: 0xFFD6CC)]
        case .packing: [Color(hex: 0xE3F0F4), Color(hex: 0xF3E1EC)]
        case .waiting: [Color(hex: 0xE9D3E6), Color(hex: 0xF3C9CC)]
        default: night ? CloudPalette.nightWall : CloudPalette.wall
        }
    }

    private var rain: some View {
        Canvas { context, size in
            for i in 0..<34 {
                let x = CGFloat((i * 37) % 100) / 100 * size.width, y = CGFloat((i * 61) % 97) / 100 * size.height
                var drop = Path()
                drop.move(to: CGPoint(x: x, y: y))
                drop.addLine(to: CGPoint(x: x - size.height * 0.012, y: y + size.height * 0.05))
                context.stroke(drop, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: max(1, size.height * 0.009), lineCap: .round))
            }
        }
    }

    private var stars: some View {
        Canvas { context, size in
            for i in 0..<16 {
                let x = CGFloat((i * 43 + 9) % 100) / 100 * size.width, y = CGFloat((i * 29 + 5) % 58) / 100 * size.height
                let r = size.height * (i % 3 == 0 ? 0.009 : 0.006)
                context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.85)))
            }
        }
    }

    private func railing(_ size: CGSize) -> some View {
        Canvas { context, size in
            let h = size.height, step = h * 0.085
            var x = step / 2
            while x < size.width {
                context.fill(Path(CGRect(x: x, y: h * 0.56, width: h * 0.018, height: h * 0.25)), with: .color(Color(hex: 0xE6DBF5).opacity(0.8)))
                x += step
            }
            context.fill(Path(roundedRect: CGRect(x: -4, y: h * 0.535, width: size.width + 8, height: h * 0.032), cornerRadius: h * 0.015), with: .color(Color(hex: 0xF6F0FF)))
        }
    }

    /// A drooping string of bulbs from edge to edge.
    private func fairyLights(_ size: CGSize, color: Color, at y: CGFloat) -> some View {
        Canvas { context, size in
            let h = size.height, spans = max(1, Int((size.width / h).rounded()))
            for span in 0..<spans {
                let a = size.width * CGFloat(span) / CGFloat(spans), b = size.width * CGFloat(span + 1) / CGFloat(spans)
                var wire = Path()
                wire.move(to: CGPoint(x: a, y: h * y))
                wire.addQuadCurve(to: CGPoint(x: b, y: h * y), control: CGPoint(x: (a + b) / 2, y: h * (y + 0.16)))
                context.stroke(wire, with: .color(.white.opacity(0.5)), lineWidth: max(0.7, h * 0.005))
                for i in 1..<7 {
                    let t = CGFloat(i) / 7
                    let p = CGPoint(x: a + (b - a) * t, y: h * (y + 0.32 * t * (1 - t)) + h * 0.018)
                    let r = h * 0.017
                    context.fill(Path(ellipseIn: CGRect(x: p.x - r * 2.4, y: p.y - r * 2.4, width: r * 4.8, height: r * 4.8)), with: .radialGradient(Gradient(colors: [color.opacity(0.6), color.opacity(0)]), center: p, startRadius: 0, endRadius: r * 2.4))
                    context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(color))
                }
            }
        }
    }

    /// Hanging lamps and a striped counter awning.
    private func cafe(_ size: CGSize) -> some View {
        Canvas { context, size in
            let h = size.height, step = h * 0.09
            var x: CGFloat = 0, i = 0
            while x < size.width {
                let color = i % 2 == 0 ? Color(hex: 0xA9C077) : .white
                context.fill(Path(CGRect(x: x, y: 0, width: step, height: h * 0.05)), with: .color(color))
                context.fill(Path(ellipseIn: CGRect(x: x, y: h * 0.025, width: step, height: h * 0.05)), with: .color(color))
                x += step; i += 1
            }
        }
    }

    // MARK: What she's doing

    /// `s` is the stage's side. Positions are shares of it.
    @ViewBuilder
    private func stage(_ s: CGFloat) -> some View {
        ZStack {
            behind(s)
            switch scene {
            case .breakfast, .dinner, .study: table(s)
            case .walk, .picnic, .fetch: yard(s)
            case .skincare: skincare(s)
            case .bath: bath(s)
            case .sleep, .hotWaterNap: bed(s)
            case .waiting: waiting(s)
            case .drizzle: umbrella(s)
            case .guitar: campfire(s)
            case .gaming: gameRoom(s)
            case .journal: balcony(s)
            case .packing: hallway(s)
            case .cozyTea: fort(s)
            case .cuddle: sofa(s)
            }
        }
    }

    private func draw(_ body: @escaping (Pen) -> Void) -> some View {
        Canvas { context, size in body(Pen(context: context, side: min(size.width, size.height))) }
    }

    private func cloud(_ s: CGFloat, _ face: FuzzyCloud.Face, width: CGFloat, x: CGFloat, y: CGFloat, paws: Bool = true) -> some View {
        FuzzyCloud(face: face, gloomy: scene == .drizzle, paws: paws)
            .frame(width: s * width).position(x: s * x, y: s * y)
    }

    /// On top of what she's holding.
    private func paws(_ s: CGFloat, width: CGFloat, x: CGFloat, y: CGFloat) -> some View {
        CloudPaws(gloomy: scene == .drizzle).frame(width: s * width).position(x: s * x, y: s * y)
    }

    private func pup(_ s: CGFloat, _ mood: CloudPup.Mood = .happy, width: CGFloat = 0.36, x: CGFloat, y: CGFloat, spa: Bool = false) -> some View {
        CloudPup(mood: mood, spa: spa).frame(width: s * width).position(x: s * x, y: s * y)
    }

    @ViewBuilder
    private func behind(_ s: CGFloat) -> some View {
        if hasWindow {
            SceneWindow(sky: scene.sky, raining: scene == .drizzle)
                .frame(width: s * 0.23, height: s * 0.25)
                .position(x: s * 0.83, y: s * 0.19)
        }
    }

    // MARK: At the table

    private func table(_ s: CGFloat) -> some View {
        ZStack {
            if scene == .study {
                cloud(s, .focused, width: 0.70, x: 0.46, y: 0.58)
                // Round glasses.
                draw { pen in
                    for x in [0.385, 0.535] as [CGFloat] {
                        pen.context.stroke(Path(ellipseIn: pen.rect(x, 0.555, 0.055, 0.055)), with: .color(Color(hex: 0xD9608A)), lineWidth: 0.013 * pen.side)
                    }
                    pen.line([(0.44, 0.55), (0.48, 0.55)], 0.011, Color(hex: 0xD9608A))
                }
            } else {
                pup(s, width: 0.42, x: 0.79, y: 0.68)
                cloud(s, scene == .dinner ? .beaming : .smiling, width: 0.64, x: 0.34, y: 0.57)
            }
            draw { pen in
                // A cloth with scallops, on a round-edged table.
                pen.box(0.5, 0.93, 0.48, 0.13, corner: 0.06, Color(hex: 0xFFF6F8), to: Color(hex: 0xF9DCE6))
                for i in 0..<8 { pen.oval(0.08 + CGFloat(i) * 0.12, 0.895, 0.06, 0.035, Color(hex: 0xF6B3C8)) }
                pen.box(0.5, 0.855, 0.48, 0.045, corner: 0.04, .white, to: Color(hex: 0xFFEFF4))
                switch scene {
                case .breakfast:
                    CloudProps.pancakes(pen, 0.33, 0.855)
                    CloudProps.dish(pen, 0.79, 0.865)
                case .dinner:
                    CloudProps.ramen(pen, 0.33, 0.865)
                    CloudProps.dish(pen, 0.79, 0.865)
                default:
                    CloudProps.laptop(pen, 0.46, 0.855)
                    CloudProps.mug(pen, 0.82, 0.80, Color(hex: 0xF8F4EC), filling: Color(hex: 0xA9BF6A))
                }
            }
        }
    }

    // MARK: Outside

    private func yard(_ s: CGFloat) -> some View {
        ZStack {
            draw { pen in
                switch scene {
                case .walk:
                    pen.box(0.90, 0.60, 0.02, 0.10, corner: 0.01, Color(hex: 0xA5765A))
                    for (x, y, r) in [(0.84, 0.46, 0.085), (0.96, 0.46, 0.085), (0.90, 0.37, 0.10)] as [(CGFloat, CGFloat, CGFloat)] { pen.oval(x, y, r, r, Color(hex: 0xA9C077), to: Color(hex: 0x8CA658)) }
                case .picnic:
                    pen.oval(0.86, 0.17, 0.075, 0.075, Color(hex: 0xFFDF7E))
                    // A gingham blanket.
                    let corners: [(CGFloat, CGFloat)] = [(0.14, 0.78), (0.86, 0.78), (0.98, 0.97), (0.02, 0.97)]
                    pen.shape(corners, Color(hex: 0xFFF3F6))
                    for i in stride(from: 0, to: 6, by: 2) {
                        let a = CGFloat(i) / 6, b = CGFloat(i + 1) / 6
                        pen.shape([(0.14 + 0.72 * a, 0.78), (0.14 + 0.72 * b, 0.78), (0.02 + 0.96 * b, 0.97), (0.02 + 0.96 * a, 0.97)], Color(hex: 0xF58CA9).opacity(0.5))
                    }
                    for (y, inset) in [(0.81, 0.12), (0.89, 0.07)] as [(CGFloat, CGFloat)] {
                        pen.shape([(inset, y), (1 - inset, y), (1 - inset + 0.02, y + 0.035), (inset - 0.02, y + 0.035)], Color(hex: 0xF58CA9).opacity(0.5))
                    }
                default:
                    pen.oval(0.84, 0.20, 0.08, 0.08, Color(hex: 0xFFC98A).opacity(0.9))
                }
            }
            switch scene {
            case .walk:
                cloud(s, .happy, width: 0.64, x: 0.33, y: 0.63)
                pup(s, width: 0.38, x: 0.80, y: 0.76)
                draw { pen in pen.curve((0.46, 0.76), (0.60, 0.92), (0.75, 0.835), 0.012, Color(hex: 0xE4648B)) }
                paws(s, width: 0.64, x: 0.33, y: 0.63)
            case .picnic:
                cloud(s, .beaming, width: 0.64, x: 0.35, y: 0.62, paws: false)
                pup(s, width: 0.38, x: 0.80, y: 0.74)
                draw { pen in
                    CloudProps.watermelon(pen, 0.35, 0.70, 0.13)
                    CloudProps.watermelon(pen, 0.80, 0.885, 0.075)
                }
                paws(s, width: 0.64, x: 0.35, y: 0.62)
            default:
                cloud(s, .beaming, width: 0.64, x: 0.34, y: 0.64)
                // Mid-leap after the ball.
                draw { pen in
                    pen.oval(0.79, 0.90, 0.11, 0.018, .black.opacity(0.12))
                    var arc = Path()
                    arc.move(to: pen.point(0.50, 0.46))
                    arc.addQuadCurve(to: pen.point(0.86, 0.36), control: pen.point(0.68, 0.22))
                    pen.context.stroke(arc, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: 0.010 * pen.side, lineCap: .round, dash: [0.02 * pen.side, 0.028 * pen.side]))
                    pen.oval(0.875, 0.38, 0.042, 0.042, Color(hex: 0xE6F06A), to: Color(hex: 0xC3D63C))
                    pen.curve((0.845, 0.355), (0.875, 0.38), (0.85, 0.41), 0.008, .white)
                }
                CloudPup().frame(width: s * 0.38).rotationEffect(.degrees(12)).position(x: s * 0.79, y: s * 0.64)
            }
        }
    }

    // MARK: Looking after herself

    private func skincare(_ s: CGFloat) -> some View {
        ZStack {
            draw { pen in
                // A shelf of little bottles.
                guard !hidesCorner else { return }
                pen.box(0.80, 0.335, 0.17, 0.012, corner: 0.01, .white)
                pen.box(0.69, 0.27, 0.030, 0.052, corner: 0.012, Color(hex: 0xC8B4FF)); pen.box(0.69, 0.208, 0.014, 0.014, corner: 0.004, .white)
                pen.box(0.79, 0.285, 0.040, 0.037, corner: 0.014, Color(hex: 0xA3E2DC)); pen.box(0.79, 0.24, 0.042, 0.012, corner: 0.006, .white)
                pen.box(0.90, 0.262, 0.027, 0.060, corner: 0.012, Color(hex: 0xFFC97F)); pen.box(0.90, 0.19, 0.012, 0.016, corner: 0.004, .white)
            }
            pup(s, .calm, width: 0.40, x: 0.80, y: 0.76, spa: true)
            cloud(s, .happy, width: 0.70, x: 0.36, y: 0.62, paws: false)
            draw { pen in
                // Clay mask, cucumbers and a bow headband.
                let c = { (x: CGFloat, y: CGFloat) in (0.01 + 0.0315 + x * 0.637, 0.62 - 0.269 + 0.0315 + y * 0.475) }
                let cheek = c(0.5, 0.505)
                pen.oval(cheek.0, cheek.1, 0.185, 0.10, Color(hex: 0xCFE3B0).opacity(0.95), to: Color(hex: 0xB7D192))
                for x in [0.37, 0.63] as [CGFloat] { let e = c(x, 0.44); CloudProps.cucumber(pen, e.0, e.1, 0.052) }
                let m = c(0.5, 0.60)
                pen.curve((m.0 - 0.032, m.1), (m.0, m.1 + 0.032), (m.0 + 0.032, m.1), 0.011, CloudPalette.eye)
                let a = c(0.20, 0.26), b = c(0.5, 0.06), d = c(0.80, 0.26)
                pen.curve(a, (b.0, b.1 + 0.005), d, 0.048, Color(hex: 0xF58CA9))
                let k = c(0.5, 0.135)
                pen.turned(18, about: k.0, k.1) { $0.oval(k.0 - 0.052, k.1, 0.052, 0.034, Color(hex: 0xFF9DB8), to: Color(hex: 0xF0789B)) }
                pen.turned(-18, about: k.0, k.1) { $0.oval(k.0 + 0.052, k.1, 0.052, 0.034, Color(hex: 0xFF9DB8), to: Color(hex: 0xF0789B)) }
                pen.oval(k.0, k.1, 0.02, 0.022, Color(hex: 0xE4648B))
            }
            paws(s, width: 0.70, x: 0.36, y: 0.62)
        }
    }

    private func bath(_ s: CGFloat) -> some View {
        ZStack {
            draw { pen in
                // Tiles.
                for i in 0..<3 { for j in 0..<4 {
                    pen.box(0.14 + CGFloat(j) * 0.24, 0.10 + CGFloat(i) * 0.20, 0.11, 0.09, corner: 0.025, .white.opacity(0.28))
                } }
            }
            pup(s, width: 0.36, x: 0.84, y: 0.56)
            cloud(s, .cozy, width: 0.66, x: 0.42, y: 0.52)
            draw { pen in
                // The tub, with bubbles piled over the edge.
                for x in [0.17, 0.83] as [CGFloat] { pen.oval(x, 0.955, 0.045, 0.028, Color(hex: 0xFFC97F)) }
                pen.box(0.5, 0.84, 0.46, 0.115, corner: 0.10, .white, to: Color(hex: 0xE6DDF4))
                pen.box(0.5, 0.735, 0.485, 0.026, corner: 0.026, .white, to: Color(hex: 0xF3ECFA))
                for (x, y, r) in [(0.10, 0.70, 0.045), (0.18, 0.685, 0.058), (0.28, 0.70, 0.050), (0.37, 0.69, 0.042), (0.47, 0.695, 0.052), (0.57, 0.68, 0.058), (0.67, 0.70, 0.045), (0.12, 0.745, 0.035), (0.23, 0.75, 0.042), (0.53, 0.745, 0.045), (0.62, 0.75, 0.032)] as [(CGFloat, CGFloat, CGFloat)] {
                    pen.oval(x, y, r, r, .white, to: Color(hex: 0xE4EEFB))
                }
                CloudProps.duck(pen, 0.80, 0.69)
                // A bit of foam as a hat.
                for (x, y, r) in [(0.36, 0.335, 0.035), (0.42, 0.31, 0.045), (0.485, 0.335, 0.035)] as [(CGFloat, CGFloat, CGFloat)] { pen.oval(x, y, r, r, .white, to: Color(hex: 0xDDE9FA)) }
                for (x, y, r) in [(0.12, 0.42, 0.034), (0.70, 0.30, 0.028)] as [(CGFloat, CGFloat, CGFloat)] { CloudProps.bubble(pen, x, y, r) }
            }
        }
    }

    /// On the rug, waiting to hear how her day went.
    private func waiting(_ s: CGFloat) -> some View {
        ZStack {
            draw { pen in
                pen.oval(0.5, 0.885, 0.46, 0.085, Color(hex: 0xFFF3F6), to: Color(hex: 0xF7CBD9))
                pen.oval(0.5, 0.885, 0.37, 0.060, Color(hex: 0xF9D9E3))
            }
            pup(s, .calm, width: 0.38, x: 0.80, y: 0.72)
            cloud(s, .down, width: 0.68, x: 0.37, y: 0.63, paws: false)
            draw { pen in
            }
            paws(s, width: 0.68, x: 0.37, y: 0.63)
        }
    }

    // MARK: In bed

    /// The whole bed from the side: headboard, pillow, covers, legs.
    private func bed(_ s: CGFloat) -> some View {
        let nap = scene == .hotWaterNap
        let cover = nap ? Color(hex: 0xFFC4D5) : Color(hex: 0xCDBBF7), deep = nap ? Color(hex: 0xEE9DB8) : Color(hex: 0xA48EDD)
        let fold = nap ? Color(hex: 0xFFEAF0) : Color(hex: 0xEFE8FF)
        let wood = Color(hex: 0xDDAA85), woodDeep = Color(hex: 0xBC8663)
        return ZStack {
            draw { pen in
                pen.oval(0.5, 0.955, 0.47, 0.03, Color(hex: 0xFFF3F6).opacity(night ? 0.25 : 0.8))
                for x in [0.10, 0.90] as [CGFloat] { pen.box(x, 0.915, 0.022, 0.045, corner: 0.01, woodDeep) }
                pen.box(0.075, 0.665, 0.042, 0.235, corner: 0.042, wood, to: woodDeep)
                pen.box(0.5, 0.865, 0.44, 0.032, corner: 0.015, wood, to: woodDeep)
                pen.box(0.5, 0.805, 0.425, 0.05, corner: 0.035, .white, to: Color(hex: 0xEDE4F5))
                pen.turned(-12, about: 0.21, 0.70) { $0.box(0.21, 0.70, 0.115, 0.075, corner: 0.07, .white, to: Color(hex: 0xE6DBF2)) }
            }
            FuzzyCloud(face: .sleepy, paws: false).frame(width: s * 0.50).rotationEffect(.degrees(-7)).position(x: s * 0.335, y: s * 0.60)
            draw { pen in
                // Covers over a round tummy.
                var quilt = Path()
                quilt.move(to: pen.point(0.35, 0.845))
                quilt.addCurve(to: pen.point(0.56, 0.625), control1: pen.point(0.35, 0.72), control2: pen.point(0.43, 0.625))
                quilt.addCurve(to: pen.point(0.925, 0.745), control1: pen.point(0.72, 0.625), control2: pen.point(0.80, 0.72))
                quilt.addLine(to: pen.point(0.925, 0.845))
                quilt.closeSubpath()
                pen.context.fill(quilt, with: .linearGradient(Gradient(colors: [cover, deep]), startPoint: pen.point(0.5, 0.62), endPoint: pen.point(0.5, 0.86)))
                // The folded-back edge, and a scalloped hem.
                pen.curve((0.365, 0.835), (0.375, 0.665), (0.545, 0.635), 0.052, fold)
                for i in 0..<9 { pen.oval(0.375 + CGFloat(i) * 0.067, 0.845, 0.036, 0.022, fold) }
                pen.box(0.935, 0.785, 0.032, 0.115, corner: 0.032, wood, to: woodDeep)
                for (x, y, size) in [(0.43, 0.36, 0.034), (0.50, 0.28, 0.046)] as [(CGFloat, CGFloat, CGFloat)] {
                    pen.line([(x - size / 2, y - size / 2), (x + size / 2, y - size / 2), (x - size / 2, y + size / 2), (x + size / 2, y + size / 2)], 0.012, night ? .white.opacity(0.9) : Color(hex: 0xB98AA0))
                }
            }
            if nap {
                // Her bear heating pad, right where it helps.
                Image("cloud-bear").resizable().scaledToFit().frame(height: s * 0.32).rotationEffect(.degrees(8)).position(x: s * 0.64, y: s * 0.55)
            } else {
                pup(s, .asleep, width: 0.31, x: 0.75, y: 0.565)
            }
        }
    }

    // MARK: Out and about

    private func umbrella(_ s: CGFloat) -> some View {
        ZStack {
            pup(s, .calm, width: 0.34, x: 0.78, y: 0.76)
            cloud(s, .soft, width: 0.58, x: 0.36, y: 0.70, paws: false)
            draw { pen in
                pen.line([(0.46, 0.36), (0.46, 0.78)], 0.018, Color(hex: 0xA5765A))
                // A pink umbrella big enough for two.
                var top = Path()
                top.move(to: pen.point(0.04, 0.50))
                top.addCurve(to: pen.point(0.94, 0.50), control1: pen.point(0.12, 0.20), control2: pen.point(0.86, 0.20))
                for i in (0..<5).reversed() {
                    let a = 0.04 + 0.18 * CGFloat(i), b = a + 0.18
                    top.addQuadCurve(to: pen.point(a, 0.50), control: pen.point((a + b) / 2, 0.445))
                }
                pen.context.fill(top, with: .linearGradient(Gradient(colors: [Color(hex: 0xFF9DB8), Color(hex: 0xEE7499)]), startPoint: pen.point(0.5, 0.27), endPoint: pen.point(0.5, 0.5)))
                for x in [0.22, 0.40, 0.58, 0.76] as [CGFloat] { pen.curve((0.49, 0.275), ((x + 0.49) / 2 + (x - 0.49) * 0.35, 0.33), (x, 0.495), 0.007, .white.opacity(0.6)) }
                pen.box(0.49, 0.262, 0.010, 0.022, corner: 0.01, Color(hex: 0xEE7499))
                // Puddles.
                for (x, y, w) in [(0.56, 0.94, 0.12), (0.10, 0.90, 0.07)] as [(CGFloat, CGFloat, CGFloat)] { pen.oval(x, y, w, 0.018, Color(hex: 0xD3E2F2).opacity(0.9)) }
            }
            paws(s, width: 0.58, x: 0.36, y: 0.70)
        }
    }

    private func campfire(_ s: CGFloat) -> some View {
        ZStack {
            pup(s, width: 0.35, x: 0.83, y: 0.69)
            cloud(s, .beaming, width: 0.64, x: 0.35, y: 0.60, paws: false)
            draw { pen in
                CloudProps.ukulele(pen, 0.34, 0.74)
                CloudProps.note(pen, 0.66, 0.34, .white)
                // The fire.
                var glow = pen.context
                glow.addFilter(.blur(radius: pen.side * 0.04))
                Pen(context: glow, side: pen.side).oval(0.65, 0.87, 0.12, 0.08, Color(hex: 0xFFB347).opacity(0.65))
                pen.turned(14, about: 0.65, 0.925) { $0.box(0.65, 0.925, 0.085, 0.016, corner: 0.014, Color(hex: 0x9A6748)) }
                pen.turned(-14, about: 0.65, 0.925) { $0.box(0.65, 0.925, 0.085, 0.016, corner: 0.014, Color(hex: 0xB57C58)) }
                for (w, top, color) in [(0.055, 0.755, 0xFF8A4C), (0.038, 0.80, 0xFFB84D), (0.020, 0.845, 0xFFF0A8)] as [(CGFloat, CGFloat, UInt32)] {
                    var flame = Path()
                    flame.move(to: pen.point(0.65, top))
                    flame.addCurve(to: pen.point(0.65, 0.915), control1: pen.point(0.65 + w * 1.1, top + 0.06), control2: pen.point(0.65 + w * 1.5, 0.915))
                    flame.addCurve(to: pen.point(0.65, top), control1: pen.point(0.65 - w * 1.5, 0.915), control2: pen.point(0.65 - w * 0.9, top + 0.08))
                    pen.context.fill(flame, with: .color(Color(hex: color)))
                }
            }
            paws(s, width: 0.64, x: 0.35, y: 0.60)
        }
    }

    private func gameRoom(_ s: CGFloat) -> some View {
        ZStack {
            draw { pen in
                // Beanbags.
                pen.oval(0.37, 0.80, 0.35, 0.145, Color(hex: 0xFFB2A1), to: Color(hex: 0xF0837F))
                pen.oval(0.82, 0.87, 0.16, 0.075, Color(hex: 0x9FE0D6), to: Color(hex: 0x67BDB8))
            }
            pup(s, width: 0.35, x: 0.82, y: 0.72)
            cloud(s, .beaming, width: 0.66, x: 0.37, y: 0.60, paws: false)
            draw { pen in
                // Headphones that follow her round head.
                pen.curve((0.155, 0.56), (0.17, 0.315), (0.37, 0.318), 0.032, Color(hex: 0xC8B4FF))
                pen.curve((0.37, 0.318), (0.57, 0.315), (0.585, 0.56), 0.032, Color(hex: 0xC8B4FF))
                for x in [0.145, 0.595] as [CGFloat] { pen.oval(x, 0.585, 0.040, 0.064, Color(hex: 0xEDE4FF), to: Color(hex: 0xA88BF0)) }
                CloudProps.controller(pen, 0.37, 0.745)
            }
            paws(s, width: 0.66, x: 0.37, y: 0.60)
        }
    }

    private func balcony(_ s: CGFloat) -> some View {
        ZStack {
            draw { pen in
                if !hidesCorner { pen.oval(0.83, 0.17, 0.075, 0.075, Color(hex: 0xFFE9A8)); pen.oval(0.865, 0.15, 0.065, 0.065, Color(hex: 0x3C3566)) }
                CloudProps.plant(pen, 0.06, 0.78)
                pen.box(0.38, 0.875, 0.31, 0.05, corner: 0.05, Color(hex: 0xF7A8BF), to: Color(hex: 0xE07D9D))
            }
            pup(s, .asleep, width: 0.36, x: 0.82, y: 0.75)
            cloud(s, .focused, width: 0.64, x: 0.38, y: 0.63, paws: false)
            draw { pen in CloudProps.book(pen, 0.38, 0.775) }
            paws(s, width: 0.64, x: 0.38, y: 0.63)
        }
    }

    private func hallway(_ s: CGFloat) -> some View {
        ZStack {
            draw { pen in
                // The front door, with a heart window, and a mat.
                pen.box(0.36, 0.545, 0.235, 0.305, corner: 0.05, .white)
                pen.box(0.36, 0.555, 0.205, 0.295, corner: 0.035, Color(hex: 0xF7A8BF), to: Color(hex: 0xE98BA8))
                pen.heart(0.36, 0.345, 0.040, Color(hex: 0xFFF3C4))
                pen.oval(0.53, 0.60, 0.022, 0.022, Color(hex: 0xFFD166), to: Color(hex: 0xE8A93A))
                pen.oval(0.5, 0.915, 0.40, 0.045, Color(hex: 0xBFCB8C), to: Color(hex: 0x9DB06B))
            }
            pup(s, width: 0.38, x: 0.81, y: 0.73)
            cloud(s, .smiling, width: 0.64, x: 0.36, y: 0.65, paws: false)
            draw { pen in CloudProps.tote(pen, 0.36, 0.835) }
            paws(s, width: 0.64, x: 0.36, y: 0.65)
        }
    }

    /// A blanket fort with cushions.
    private func fort(_ s: CGFloat) -> some View {
        ZStack {
            draw { pen in
                pen.shape([(0.47, 0.27), (0.99, 0.90), (0.01, 0.90)], Color(hex: 0xFFB9A8))
                pen.shape([(0.47, 0.27), (0.60, 0.90), (0.01, 0.90)], Color(hex: 0xFFC9BA))
                pen.shape([(0.47, 0.38), (0.91, 0.90), (0.09, 0.90)], Color(hex: 0x9E6A72))
                var glow = pen.context
                glow.addFilter(.blur(radius: pen.side * 0.06))
                Pen(context: glow, side: pen.side).oval(0.47, 0.72, 0.24, 0.17, Color(hex: 0xFFD58A).opacity(0.8))
                // Dots on the blanket, and bulbs round the opening.
                for i in 0..<6 {
                    let t = CGFloat(i) / 5
                    for x in [0.47 - 0.36 * t, 0.47 + 0.42 * t] { pen.oval(x, 0.395 + 0.46 * t, 0.013, 0.013, Color(hex: 0xFFE9A8)) }
                }
                pen.oval(0.5, 0.905, 0.44, 0.052, Color(hex: 0xC9B6F4), to: Color(hex: 0xA993E0))
            }
            pup(s, width: 0.34, x: 0.77, y: 0.755)
            cloud(s, .soft, width: 0.56, x: 0.37, y: 0.69, paws: false)
            draw { pen in CloudProps.mug(pen, 0.37, 0.82) }
            paws(s, width: 0.56, x: 0.37, y: 0.69)
        }
    }

    // MARK: On the sofa

    private func sofa(_ s: CGFloat) -> some View {
        ZStack {
            draw { pen in
                let cloth = Color(hex: 0xB9C98A), deep = Color(hex: 0x96A964)
                CloudProps.plant(pen, 0.06, 0.46); pen.box(0.06, 0.512, 0.075, 0.011, corner: 0.01, .white)
                pen.box(0.5, 0.69, 0.44, 0.22, corner: 0.11, cloth, to: deep)
                for x in [0.14, 0.86] as [CGFloat] { pen.box(x, 0.965, 0.016, 0.03, corner: 0.01, Color(hex: 0xC0906F)) }
            }
            cloud(s, .cozy, width: 0.64, x: 0.38, y: 0.575, paws: false)
            draw { pen in
                let cloth = Color(hex: 0xC6D49B), deep = Color(hex: 0x9DB06B)
                pen.box(0.5, 0.875, 0.44, 0.065, corner: 0.05, cloth, to: deep)
                for x in [0.055, 0.945] as [CGFloat] { pen.box(x, 0.79, 0.065, 0.145, corner: 0.06, cloth, to: deep) }
            }
            pup(s, .asleep, width: 0.42, x: 0.63, y: 0.70)
        }
    }
}

private struct SceneWindow: View {
    let sky: MascotScene.Sky
    var raining = false

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let shape = RoundedRectangle(cornerRadius: w * 0.28, style: .continuous)
            ZStack {
                LinearGradient(colors: raining ? [Color(hex: 0xB9C3DA), Color(hex: 0xD5DAE8)] : CloudPalette.sky(sky), startPoint: .top, endPoint: .bottom)
                if raining {
                    ForEach(0..<8, id: \.self) { i in
                        Capsule().fill(Color(hex: 0x7F97CC)).frame(width: max(1.2, w * 0.04), height: h * 0.13).rotationEffect(.degrees(12))
                            .position(x: w * (0.18 + CGFloat(i % 4) * 0.22), y: h * (0.28 + CGFloat(i / 4) * 0.42 + CGFloat(i % 2) * 0.12))
                    }
                } else if sky == .night {
                    Image(systemName: "moon.fill").font(.system(size: w * 0.34)).foregroundStyle(Color(hex: 0xFFE08A)).position(x: w * 0.62, y: h * 0.36)
                    ForEach([(0.25, 0.25), (0.30, 0.68), (0.72, 0.76)], id: \.1) { p in
                        Circle().fill(.white).frame(width: w * 0.05).position(x: w * p.0, y: h * p.1)
                    }
                } else {
                    Circle().fill(sky == .day ? Color(hex: 0xFFE27A) : Color(hex: 0xFFB27A)).frame(width: w * 0.36)
                        .position(x: w * 0.36, y: h * (sky == .day ? 0.34 : 0.70))
                }
                Rectangle().fill(.white).frame(width: max(1.5, w * 0.05))
                Rectangle().fill(.white).frame(height: max(1.5, w * 0.05))
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white, lineWidth: max(2, w * 0.09)))
        }
    }
}
