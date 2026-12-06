import SwiftUI

/// «¿Lo apunto así?»: the voice note as a small paper note you can correct before it is saved.
/// Change the name, the day and time, or whether it is a note or a calendar event.
/// ↩ saves it, esc throws it away.
struct ConfirmNote: View {
    @State var draft: NidoStore.PendingVoice
    let save: (NidoStore.PendingVoice) -> Void
    let discard: () -> Void

    private let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
    private let es = Locale(identifier: "es_ES")

    /// The days to choose from: today and the next three weeks (and the chosen day if it is later).
    private var days: [Date] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let chosen = cal.startOfDay(for: draft.date)
        let count = max(21, (cal.dateComponents([.day], from: today, to: chosen).day ?? 0) + 1)
        return (0..<count).compactMap { cal.date(byAdding: .day, value: $0, to: today) }
    }

    /// Keeps the time, moves the day.
    private func pick(_ day: Date) {
        let cal = Calendar.current
        let t = cal.dateComponents([.hour, .minute], from: draft.date)
        draft.date = cal.date(bySettingHour: t.hour ?? 9, minute: t.minute ?? 0, second: 0, of: day)!
    }

    private func shiftTime(_ minutes: Int) {
        draft.date = draft.date.addingTimeInterval(TimeInterval(minutes * 60))
    }

    private func dayLabel(_ day: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(day) { return "HOY" }
        if cal.isDateInTomorrow(day) { return "MAÑ" }
        return day.formatted(.dateTime.weekday(.abbreviated).locale(es)).uppercased().replacingOccurrences(of: ".", with: "")
    }

    /// «miércoles, 9 de diciembre», in plain words under the day row.
    private var dayInWords: String {
        draft.date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(es))
    }

    private func label(_ text: String) -> some View {
        Text(text).font(Theme.dots(11)).foregroundStyle(Theme.textSecondary)
    }

    private func roundButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .bold))
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.white.opacity(0.6)))
        }
        .buttonStyle(.nido)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: draft.kind == .event ? "calendar" : "note.text")
                    .font(.system(size: 13, weight: .semibold))
                Text("¿LO APUNTO ASÍ?").font(Theme.dots(11))
                Spacer()
                // Nota / Calendario, in Nido's own capsule rather than the system accent colour.
                HStack(spacing: 0) {
                    ForEach(NidoStore.PendingVoice.Kind.allCases, id: \.self) { kind in
                        Button { withAnimation(.easeOut(duration: 0.15)) { draft.kind = kind } } label: {
                            Text(kind.rawValue)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(draft.kind == kind ? Color.white : Theme.textSecondary)
                                .padding(.horizontal, 10).frame(height: 24)
                                .background(Capsule().fill(draft.kind == kind ? Theme.ink.opacity(0.9) : .clear))
                        }
                        .buttonStyle(.nido)
                    }
                }
                .padding(3)
                .background(Capsule().fill(Color.white.opacity(0.45)))
            }

            TextField(text: $draft.title, prompt: Text("")) { Text("Nombre") }
                .textFieldStyle(.plain)
                .foregroundStyle(Theme.text)
                .nidoPlaceholder("Nombre", show: draft.title.isEmpty, font: Theme.text(17, .semibold))
                .font(Theme.text(17, .semibold))
                .padding(.horizontal, 10).frame(height: 34)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.55)))
                .onSubmit { save(draft) }

            if draft.kind == .event || (draft.kind == .task && draft.dated) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        label("DÍA")
                        Spacer()
                        Text(dayInWords).font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.textSecondary)
                    }
                    // Every day is a button in the card itself, no pop-up to fight with.
                    ScrollViewReader { proxy in
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(days, id: \.self) { day in
                                    let selected = Calendar.current.isDate(day, inSameDayAs: draft.date)
                                    Button { pick(day) } label: {
                                        VStack(spacing: 3) {
                                            Text(dayLabel(day)).font(Theme.dots(9))
                                                .opacity(selected ? 0.8 : 0.55)
                                            Text("\(Calendar.current.component(.day, from: day))")
                                                .font(.system(size: 13, weight: .semibold))
                                                .monospacedDigit()
                                        }
                                        .foregroundStyle(selected ? Color.white : Theme.text)
                                        .frame(width: 36, height: 42)
                                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(selected ? Theme.ink.opacity(0.9) : Color.white.opacity(0.45)))
                                    }
                                    .buttonStyle(.nido)
                                    .id(Calendar.current.startOfDay(for: day))
                                }
                            }
                        }
                        .onAppear { proxy.scrollTo(Calendar.current.startOfDay(for: draft.date), anchor: .center) }
                    }

                    HStack {
                        label("HORA")
                        Spacer()
                    }
                    .padding(.top, 4)
                    HStack(spacing: 10) {
                        if draft.hasTime {
                            roundButton("minus") { shiftTime(-15) }
                            Text(draft.date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute().locale(es)))
                                .font(.system(size: 15, weight: .medium))
                                .monospacedDigit()
                                .frame(minWidth: 48)
                            roundButton("plus") { shiftTime(15) }
                        } else {
                            Text("Sin hora").font(.system(size: 15, weight: .medium))
                        }
                        Spacer()
                        Text("Todo el día").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.textSecondary)
                        Toggle("Todo el día", isOn: Binding(get: { !draft.hasTime }, set: { draft.hasTime = !$0 }))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                            .tint(Theme.ink)
                            .labelsHidden()
                    }
                    .padding(.horizontal, 8).frame(height: 38)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.45)))
                }
            } else {
                TextField(text: $draft.text, prompt: Text(""), axis: .vertical) { Text("Texto") }
                    .textFieldStyle(.plain)
                    .foregroundStyle(Theme.text)
                    .nidoPlaceholder("Texto", show: draft.text.isEmpty, font: Theme.text(14, .regular))
                    .lineLimit(2...3)
                    .font(Theme.text(14, .regular))
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.4)))
                Text(draft.kind == .task ? "Va a Hoy y al Bloc." : "Se guarda en el Bloc, en Clips y en Notas de Apple › Nido.")
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.textSecondary)
            }

            HStack(spacing: 10) {
                Spacer()
                Button("Descartar", action: discard)
                    .buttonStyle(.nido)
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 12).frame(height: 30)
                    .keyboardShortcut(.cancelAction)
                Button { save(draft) } label: {
                    Label("Apuntar", systemImage: "checkmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14).frame(height: 30)
                        .background(Capsule().fill(Theme.ink.opacity(0.9)))
                }
                .buttonStyle(.nido)
                .keyboardShortcut(.defaultAction)
            }
        }
        .foregroundStyle(Theme.text)
        .padding(14)
        .frame(width: 350)
        .background(ZStack { shape.fill(Theme.cardNote); GrainOverlay(shape: shape) })
        .shadow(color: Color.black.opacity(0.25), radius: 24, y: 10)
        .onChange(of: draft.kind) { _, kind in
            // Switching to Calendario with no time yet: next full hour.
            if kind == .event, draft.date < Date() { draft.date = NidoStore.nextHour(); draft.hasTime = true }
            if kind == .event { draft.dated = true }
        }
    }
}
