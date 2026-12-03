import WidgetKit
import SwiftUI

struct Entry: TimelineEntry { let date: Date }

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: Date()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [Entry(date: Date())], policy: .never))
    }
}

extension View {
    @ViewBuilder func widgetBG() -> some View {
        if #available(iOS 17.0, *) {
            self.containerBackground(.fill.tertiary, for: .widget)
        } else {
            self.background(Color(.systemBackground))
        }
    }
}

struct QuickButton: View {
    let title: String
    let icon: String
    let type: String
    let color: Color
    var body: some View {
        Link(destination: URL(string: "miagenda://add?type=\(type)")!) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.title2)
                Text(title).font(.caption2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(color.opacity(0.2))
            .cornerRadius(12)
        }
    }
}

struct WidgetView: View {
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                QuickButton(title: "Gasto", icon: "minus.circle.fill", type: "gasto", color: .red)
                QuickButton(title: "Ingreso", icon: "plus.circle.fill", type: "ingreso", color: .green)
                QuickButton(title: "Actividad", icon: "calendar.badge.plus", type: "evento", color: .blue)
            }
            HStack(spacing: 8) {
                QuickButton(title: "Ausencia", icon: "person.crop.circle.badge.xmark", type: "ausencia", color: .orange)
                QuickButton(title: "Trabajo", icon: "briefcase.fill", type: "trabajo", color: .indigo)
                QuickButton(title: "Contador", icon: "timer", type: "contador", color: .purple)
            }
        }
        .padding(8)
        .widgetBG()
    }
}

@main
struct AgendaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AgendaWidget", provider: Provider()) { _ in
            WidgetView()
        }
        .configurationDisplayName("Mi Agenda")
        .description("Añade gastos, ingresos y actividades con un toque.")
        .supportedFamilies([.systemMedium])
    }
}
