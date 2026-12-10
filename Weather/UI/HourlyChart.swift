// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

/// 48 hours as one continuous line, colored by temperature, with rain chances underneath.
struct HourlyChart: View {
    var forecast: Forecast
    var start: Date
    var unit: TemperatureUnit

    private let column: CGFloat = 54
    private let chartHeight: CGFloat = 176

    var body: some View {
        let hours = forecast.hours(from: start, count: 48)
        ScrollView(.horizontal) {
            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    draw(hours: hours, in: &context, size: size)
                }
                .frame(width: column * CGFloat(hours.count), height: chartHeight)

                HStack(spacing: 0) {
                    ForEach(Array(hours.enumerated()), id: \.element.time) { index, hour in
                        VStack(spacing: 6) {
                            Text(index == 0 ? "Now" : LocalTime.hour(hour.time, in: forecast.timeZone))
                                .font(.allo(12, index == 0 ? .semibold : .regular, relativeTo: .caption))
                                .opacity(index == 0 ? 1 : 0.7)
                            Image(systemName: hour.condition.symbol(isDay: hour.isDay))
                                .symbolRenderingMode(.multicolor)
                                .font(.system(size: 16))
                                .frame(height: 20)
                            Spacer()
                            if hour.precipitationProbability >= 20 {
                                Text("\(Int(hour.precipitationProbability.rounded()))%")
                                    .font(.allo(11, .medium, relativeTo: .caption2))
                                    .foregroundStyle(Color(hex: 0x6FB8FF))
                            }
                        }
                        .frame(width: column, height: chartHeight)
                    }
                }
            }
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -16)
        .contentMargins(.horizontal, 16, for: .scrollContent)
    }

    private func draw(hours: [HourPoint], in context: inout GraphicsContext, size: CGSize) {
        guard hours.count > 1 else { return }
        let temps = hours.map(\.temperature)
        let low = (temps.min() ?? 0) - 1
        let high = (temps.max() ?? 1) + 1
        let top: CGFloat = 84
        let bottom: CGFloat = chartHeight - 44
        func point(_ index: Int) -> CGPoint {
            let x = column * (CGFloat(index) + 0.5)
            let t = (temps[index] - low) / max(high - low, 0.1)
            return CGPoint(x: x, y: bottom - CGFloat(t) * (bottom - top))
        }

        // Rain chance as soft bars along the floor.
        for (index, hour) in hours.enumerated() where hour.precipitationProbability >= 5 {
            let h = CGFloat(hour.precipitationProbability / 100) * 26
            let rect = CGRect(x: column * CGFloat(index) + 12, y: chartHeight - 22 - h, width: column - 24, height: h)
            context.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(Color(hex: 0x6FB8FF, opacity: 0.45)))
        }

        var line = Path()
        line.move(to: point(0))
        for index in 1 ..< hours.count {
            let a = point(index - 1)
            let b = point(index)
            let mid = (a.x + b.x) / 2
            line.addCurve(to: b, control1: CGPoint(x: mid, y: a.y), control2: CGPoint(x: mid, y: b.y))
        }

        var fill = line
        fill.addLine(to: CGPoint(x: point(hours.count - 1).x, y: bottom + 10))
        fill.addLine(to: CGPoint(x: point(0).x, y: bottom + 10))
        fill.closeSubpath()

        let stops = hours.enumerated().map { index, hour in
            Gradient.Stop(color: TemperatureColor.color(celsius: hour.temperature), location: Double(index) / Double(hours.count - 1))
        }
        let gradient = Gradient(stops: stops)
        let first = CGPoint(x: point(0).x, y: 0)
        let last = CGPoint(x: point(hours.count - 1).x, y: 0)

        // The area under the line takes the line's colors and fades to nothing toward the floor.
        context.drawLayer { layer in
            layer.opacity = 0.4
            layer.fill(fill, with: .linearGradient(gradient, startPoint: first, endPoint: last))
            layer.blendMode = .destinationOut
            layer.fill(
                Path(CGRect(x: 0, y: 0, width: size.width, height: size.height)),
                with: .linearGradient(Gradient(colors: [.clear, .black]), startPoint: CGPoint(x: 0, y: top - 10), endPoint: CGPoint(x: 0, y: bottom + 10))
            )
        }
        context.stroke(line, with: .linearGradient(gradient, startPoint: first, endPoint: last), style: StrokeStyle(lineWidth: 3, lineCap: .round))

        for index in hours.indices where index % 2 == 0 || index == 0 {
            let p = point(index)
            let label = Text(unit.format(temps[index]))
                .font(.allo(13, .medium))
            context.draw(label, at: CGPoint(x: p.x, y: p.y - 14), anchor: .bottom)
            let dot = CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6)
            context.fill(Path(ellipseIn: dot), with: .color(index == 0 ? .white : TemperatureColor.color(celsius: temps[index])))
        }
    }
}
