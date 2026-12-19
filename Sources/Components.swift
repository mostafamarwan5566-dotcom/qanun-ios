import SwiftUI

enum QTheme {
    static let bgTop = Color(red: 0.043, green: 0.047, blue: 0.12)
    static let bgBottom = Color(red: 0.085, green: 0.04, blue: 0.15)
    static let card = Color(red: 0.094, green: 0.106, blue: 0.196)
    static let stroke = Color.white.opacity(0.08)
    static let accent = Color(red: 0.38, green: 0.76, blue: 1.0)
    static let accent2 = Color(red: 0.70, green: 0.48, blue: 1.0)
    static let good = Color(red: 0.24, green: 0.85, blue: 0.56)
    static let bad = Color(red: 0.97, green: 0.35, blue: 0.42)
    static let warn = Color(red: 1.0, green: 0.72, blue: 0.25)
    static let muted = Color.white.opacity(0.55)
    static let row = Color.white.opacity(0.06)
}

enum Palette {
    static let colors: [Color] = [
        Color(red: 0.96, green: 0.33, blue: 0.33),
        Color(red: 0.98, green: 0.58, blue: 0.25),
        Color(red: 0.98, green: 0.82, blue: 0.25),
        Color(red: 0.35, green: 0.82, blue: 0.45),
        Color(red: 0.25, green: 0.86, blue: 0.72),
        Color(red: 0.30, green: 0.74, blue: 0.98),
        Color(red: 0.36, green: 0.48, blue: 0.98),
        Color(red: 0.62, green: 0.44, blue: 0.98),
        Color(red: 0.95, green: 0.45, blue: 0.70),
        Color(red: 0.72, green: 0.76, blue: 0.84)
    ]

    static func color(_ index: Int) -> Color {
        colors.indices.contains(index) ? colors[index] : .gray
    }
}

struct AppBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [QTheme.bgTop, QTheme.bgBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [QTheme.accent2.opacity(0.22), Color.clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 420
            )
            RadialGradient(
                colors: [QTheme.accent.opacity(0.16), Color.clear],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 380
            )
        }
        .ignoresSafeArea()
    }
}

struct ShapeGlyph: Shape {
    let kind: Int

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = min(rect.width, rect.height)
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = w / 2

        switch ((kind % 8) + 8) % 8 {
        case 0:
            path.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: w, height: w))

        case 1:
            let side = radius * 1.84
            path.addRoundedRect(
                in: CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side),
                cornerSize: CGSize(width: radius * 0.24, height: radius * 0.24)
            )

        case 2:
            path.move(to: CGPoint(x: center.x, y: center.y - radius * 0.95))
            path.addLine(to: CGPoint(x: center.x + radius * 0.92, y: center.y + radius * 0.74))
            path.addLine(to: CGPoint(x: center.x - radius * 0.92, y: center.y + radius * 0.74))
            path.closeSubpath()

        case 3:
            path.move(to: CGPoint(x: center.x, y: center.y - radius))
            path.addLine(to: CGPoint(x: center.x + radius * 0.86, y: center.y))
            path.addLine(to: CGPoint(x: center.x, y: center.y + radius))
            path.addLine(to: CGPoint(x: center.x - radius * 0.86, y: center.y))
            path.closeSubpath()

        case 4:
            for i in 0..<6 {
                let angle = Double(i) * Double.pi / 3 - Double.pi / 2
                let point = CGPoint(
                    x: center.x + CGFloat(cos(angle)) * radius,
                    y: center.y + CGFloat(sin(angle)) * radius
                )
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()

        case 5:
            for i in 0..<10 {
                let r = i % 2 == 0 ? radius : radius * 0.45
                let angle = Double(i) * Double.pi / 5 - Double.pi / 2
                let point = CGPoint(
                    x: center.x + CGFloat(cos(angle)) * r,
                    y: center.y + CGFloat(sin(angle)) * r
                )
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()

        case 6:
            let thickness = radius * 0.72
            let arm = radius * 0.92
            let corner = CGSize(width: thickness * 0.35, height: thickness * 0.35)
            path.addRoundedRect(
                in: CGRect(x: center.x - thickness / 2, y: center.y - arm, width: thickness, height: arm * 2),
                cornerSize: corner
            )
            path.addRoundedRect(
                in: CGRect(x: center.x - arm, y: center.y - thickness / 2, width: arm * 2, height: thickness),
                cornerSize: corner
            )

        default:
            for i in 0..<5 {
                let angle = Double(i) * 2 * Double.pi / 5 - Double.pi / 2
                let point = CGPoint(
                    x: center.x + CGFloat(cos(angle)) * radius,
                    y: center.y + CGFloat(sin(angle)) * radius
                )
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()
        }

        return path
    }
}

struct GridView: View {
    let grid: Grid

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let count = max(1, grid.size)
            let spacing = max(2, side * 0.03)
            let cell = (side - spacing * CGFloat(count - 1)) / CGFloat(count)

            VStack(spacing: spacing) {
                ForEach(0..<count, id: \.self) { r in
                    HStack(spacing: spacing) {
                        ForEach(0..<count, id: \.self) { c in
                            ZStack {
                                RoundedRectangle(cornerRadius: cell * 0.2, style: .continuous)
                                    .fill(Color.white.opacity(0.055))
                                if let value = grid[r, c] {
                                    ShapeGlyph(kind: value.shape)
                                        .fill(Palette.color(value.color))
                                        .frame(width: cell * 0.66, height: cell * 0.66)
                                }
                            }
                            .frame(width: cell, height: cell)
                        }
                    }
                }
            }
            .frame(width: side, height: side)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

struct ExampleRowView: View {
    let example: ExamplePair
    var gridSide: CGFloat = 96

    var body: some View {
        HStack(spacing: 10) {
            VStack(spacing: 4) {
                Text("قبل")
                    .font(.caption2)
                    .foregroundColor(QTheme.muted)
                GridView(grid: example.before)
                    .frame(width: gridSide, height: gridSide)
            }
            Image(systemName: "arrow.left")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(QTheme.muted.opacity(0.8))
            VStack(spacing: 4) {
                Text("بعد")
                    .font(.caption2)
                    .foregroundColor(QTheme.muted)
                GridView(grid: example.after)
                    .frame(width: gridSide, height: gridSide)
            }
        }
    }
}

struct OptionCard: View {
    let grid: Grid
    let borderColor: Color
    let lineWidth: CGFloat
    let badge: String?
    let badgeColor: Color

    var body: some View {
        ZStack(alignment: .topTrailing) {
            GridView(grid: grid)
                .padding(9)
            if let badge = badge {
                Image(systemName: badge)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(badgeColor)
                    .background(Circle().fill(QTheme.card).frame(width: 24, height: 24))
                    .padding(6)
            }
        }
        .background(QTheme.row, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(borderColor, lineWidth: lineWidth)
        )
    }
}

struct PillButton: View {
    let title: String
    let icon: String
    var tint: Color = QTheme.accent
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.footnote.weight(.semibold))
                .foregroundColor(tint)
                .padding(.horizontal, 13)
                .padding(.vertical, 9)
                .background(tint.opacity(0.13), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct CardBackground: ViewModifier {
    var radius: CGFloat = 22
    func body(content: Content) -> some View {
        content
            .background(QTheme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(QTheme.stroke, lineWidth: 1)
            )
    }
}

extension View {
    func cardStyle(radius: CGFloat = 22) -> some View {
        modifier(CardBackground(radius: radius))
    }
}
