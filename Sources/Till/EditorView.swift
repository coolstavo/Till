import SwiftUI

/// Add or edit a countdown, inline in the popover.
struct EditorView: View {
    @ObservedObject var store: CountdownStore
    @FocusState private var titleFocused: Bool
    @State private var confirmDelete = false

    private let card = RoundedRectangle(cornerRadius: 18, style: .continuous)
    private static let emojis = ["⏳", "🎂", "✈️", "🎉", "🏖️", "📚", "💼", "🎄", "❤️", "🚀"]

    /// The editor works on its own copy, so fields that write once more while the view closes can't reopen it.
    @State private var working: Countdown

    init(store: CountdownStore) {
        self.store = store
        _working = State(initialValue: store.draft ?? Countdown(title: "", emoji: "⏳", date: .now, tint: .blue, repeatsYearly: false))
    }

    private var draft: Binding<Countdown> { $working }

    var body: some View {
        let tint = draft.wrappedValue.tint.color
        VStack(spacing: 12) {
            header
            titleCard(tint: tint)
            whenCard(tint: tint)
            styleCard
            footer
        }
        .tint(tint)
        .onChange(of: store.focusToken) { focus() }
        .onAppear { focus() }
    }

    private func focus() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { titleFocused = true }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            Button { store.cancelDraft() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 32, height: 32)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .help("Back  esc")

            Text(store.isNew ? "New countdown" : "Edit countdown")
                .font(.system(size: 15, weight: .semibold))
            Spacer()
            if !store.isNew {
                Button(role: .destructive) { confirmDelete = true } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.red)
                        .frame(width: 32, height: 32)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .help("Delete")
                .confirmationDialog("Delete “\(draft.wrappedValue.title)”?", isPresented: $confirmDelete) {
                    Button("Delete", role: .destructive) { store.delete(draft.wrappedValue.id) }
                }
            }
        }
    }

    // MARK: - Title + emoji

    private func titleCard(tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(draft.wrappedValue.emoji.isEmpty ? "⏳" : draft.wrappedValue.emoji)
                    .font(.system(size: 22))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(tint.opacity(0.18)))
                TextField("Title", text: draft.title, prompt: Text("What are you counting down to?"))
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, weight: .medium))
                    .focused($titleFocused)
                    .onSubmit { store.commit(working) }
            }
            HStack(spacing: 2) {
                ForEach(Self.emojis, id: \.self) { e in
                    Button { draft.wrappedValue.emoji = e } label: {
                        Text(e)
                            .font(.system(size: 15))
                            .frame(width: 26, height: 26)
                            .background(Circle().fill(draft.wrappedValue.emoji == e ? tint.opacity(0.22) : .clear))
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                TextField("", text: emojiBinding, prompt: Text("Any"))
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .multilineTextAlignment(.center)
                    .frame(width: 38, height: 24)
                    .background(Capsule().fill(.primary.opacity(0.06)))
                    .help("Type or paste any emoji (⌃⌘Space opens the picker)")
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(card.fill(.background.opacity(0.6)))
        .overlay(card.strokeBorder(.primary.opacity(0.08)))
    }

    /// Keeps only the last character typed, so the field always holds a single emoji.
    private var emojiBinding: Binding<String> {
        Binding(
            get: { Self.emojis.contains(draft.wrappedValue.emoji) ? "" : draft.wrappedValue.emoji },
            set: { new in
                if let last = new.last { draft.wrappedValue.emoji = String(last) }
            }
        )
    }

    // MARK: - When

    private func whenCard(tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("WHEN")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(tint)
                Spacer()
                DatePicker("Date", selection: draft.date, displayedComponents: [.date, .hourAndMinute])
                    .labelsHidden()
                    .datePickerStyle(.field)
            }
            HStack(spacing: 6) {
                quickChip("+5 min") { offset(minutes: 5) }
                quickChip("+25 min") { offset(minutes: 25) }
                quickChip("+1 h") { offset(minutes: 60) }
                quickChip("Tomorrow") { setDay(addingDays: 1) }
                quickChip("Next week") { setDay(addingDays: 7) }
            }
            Toggle(isOn: draft.repeatsYearly) {
                Label("Repeats every year", systemImage: "repeat")
                    .font(.system(size: 12, weight: .medium))
            }
            .toggleStyle(.switch)
            .controlSize(.mini)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            card.fill(LinearGradient(colors: [tint.opacity(0.16), tint.opacity(0.04)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(card.strokeBorder(tint.opacity(0.22)))
    }

    private func quickChip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .padding(.horizontal, 9)
                .frame(height: 24)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
    }

    /// Quick timers count from now, so tapping "+5 min" twice still means five minutes from now.
    private func offset(minutes: Int) {
        draft.wrappedValue.date = Date().addingTimeInterval(TimeInterval(minutes * 60))
        draft.wrappedValue.repeatsYearly = false
    }

    private func setDay(addingDays days: Int) {
        let cal = Calendar.current
        let day = cal.date(byAdding: .day, value: days, to: .now) ?? .now
        draft.wrappedValue.date = cal.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
    }

    // MARK: - Colour

    private var styleCard: some View {
        HStack(spacing: 8) {
            Text("COLOUR")
                .font(.system(size: 10, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(.secondary)
            Spacer()
            ForEach(Tint.allCases) { t in
                let selected = draft.wrappedValue.tint == t
                Button { withAnimation(.snappy) { draft.wrappedValue.tint = t } } label: {
                    Circle()
                        .fill(t.color.gradient)
                        .frame(width: 18, height: 18)
                        .overlay(Circle().strokeBorder(.white.opacity(selected ? 0.9 : 0), lineWidth: 2))
                        .padding(3)
                        .overlay(Circle().strokeBorder(t.color.opacity(selected ? 0.8 : 0), lineWidth: 1.5))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(t.rawValue.capitalized)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(card.fill(.background.opacity(0.6)))
        .overlay(card.strokeBorder(.primary.opacity(0.08)))
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 8) {
            Text(summary)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
            Button("Cancel") { store.cancelDraft() }
                .buttonStyle(.glass)
                .keyboardShortcut(.cancelAction)
            Button {
                store.commit(working)
            } label: {
                HStack(spacing: 5) {
                    Text(store.isNew ? "Add" : "Save")
                    Image(systemName: "return").font(.system(size: 10, weight: .bold)).opacity(0.7)
                }
                .font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(.glassProminent)
            .keyboardShortcut(.return, modifiers: .command)
            .help("Save  ⌘↩")
        }
    }

    private var summary: String {
        let d = draft.wrappedValue
        let now = Date()
        if d.isDone(now) { return "This date has already passed" }
        return "\(TimeText.short(d.remaining(now))) from now"
    }
}
