import SwiftUI

/// The popover: a hero card for the next countdown, a list of the rest, and the inline editor.
struct CountdownsView: View {
    @ObservedObject var store: CountdownStore
    var openSettings: () -> Void

    @Namespace private var glassSpace
    @State private var listHeight: CGFloat = 60

    private let card = RoundedRectangle(cornerRadius: 18, style: .continuous)

    var body: some View {
        VStack(spacing: 12) {
            if store.draft != nil {
                EditorView(store: store)
                    .id(store.draft?.id)
                    .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .trailing)).combined(with: .opacity))
            } else {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    listContent(now: context.date)
                }
                .transition(.asymmetric(insertion: .move(edge: .leading), removal: .move(edge: .leading)).combined(with: .opacity))
            }
        }
        .frame(width: 372)
        .padding(14)
        .animation(.smooth(duration: 0.3), value: store.draft != nil)
        .animation(.smooth(duration: 0.28), value: store.filter)
        .animation(.smooth(duration: 0.28), value: store.countdowns)
        .animation(.smooth(duration: 0.28), value: store.pinnedID)
    }

    // MARK: - List

    @ViewBuilder
    private func listContent(now: Date) -> some View {
        let items = store.filter == .upcoming ? store.upcoming(now) : store.done(now)
        VStack(spacing: 12) {
            header(now: now)
            if let first = items.first, store.filter == .upcoming {
                heroCard(first, now: now)
                rows(Array(items.dropFirst()), now: now)
            } else if items.isEmpty {
                emptyState
            } else {
                rows(items, now: now)
            }
            footer
        }
    }

    private func header(now: Date) -> some View {
        HStack(spacing: 10) {
            GlassEffectContainer(spacing: 14) {
                HStack(spacing: 6) {
                    ForEach(Filter.allCases) { filter in
                        filterPill(filter, count: filter == .upcoming ? store.upcoming(now).count : store.done(now).count)
                            .glassEffectID(filter.rawValue, in: glassSpace)
                    }
                }
            }
            Spacer(minLength: 0)
            circleButton("plus", help: "New countdown  ⌘N") { store.startNew() }
                .keyboardShortcut("n", modifiers: .command)
            circleButton("gearshape", help: "Settings  ⌘,", action: openSettings)
                .keyboardShortcut(",", modifiers: .command)
        }
    }

    private func filterPill(_ filter: Filter, count: Int) -> some View {
        let selected = store.filter == filter
        return Button {
            store.filter = filter
        } label: {
            HStack(spacing: 6) {
                Text(filter.label)
                Text("\(count)")
                    .font(.system(size: 10, weight: .bold).monospacedDigit())
                    .foregroundStyle(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    .contentTransition(.numericText())
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(selected ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
            .padding(.horizontal, 14)
            .frame(minHeight: 32)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(selected ? .regular.tint(.accentColor.opacity(0.25)).interactive() : .regular.interactive(), in: .capsule)
    }

    // MARK: - Hero

    private func heroCard(_ c: Countdown, now: Date) -> some View {
        let target = c.target(after: now)
        let pinned = store.pinnedID == c.id
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(c.emoji).font(.system(size: 18))
                VStack(alignment: .leading, spacing: 1) {
                    Text(c.title.uppercased())
                        .font(.system(size: 11, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(c.tint.color)
                        .lineLimit(1)
                    Text(TimeText.date(target) + (c.repeatsYearly ? " · every year" : ""))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button { store.startEditing(c) } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .help("Edit")
                pinButton(c, pinned: pinned)
            }

            HStack(alignment: .firstTextBaseline, spacing: 14) {
                ForEach(Array(TimeText.units(c.remaining(now)).enumerated()), id: \.offset) { _, part in
                    VStack(spacing: 0) {
                        Text(part.value)
                            .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                            .contentTransition(.numericText(countsDown: true))
                        Text(part.unit.uppercased())
                            .font(.system(size: 9, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .animation(.snappy, value: Int(now.timeIntervalSince1970))

            ProgressView(value: c.progress(now))
                .progressViewStyle(.linear)
                .tint(c.tint.color)
        }
        .padding(14)
        .background(card.fill(LinearGradient(colors: [c.tint.color.opacity(0.2), c.tint.color.opacity(0.05)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing)))
        .overlay(card.strokeBorder(c.tint.color.opacity(0.25)))
        .contentShape(card)
        .onTapGesture { store.startEditing(c) }
        .contextMenu { rowMenu(c) }
        .help("Click to edit")
    }

    // MARK: - Rows

    @ViewBuilder
    private func rows(_ items: [Countdown], now: Date) -> some View {
        if !items.isEmpty {
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(items) { c in
                        CountdownRow(countdown: c, now: now, pinned: store.pinnedID == c.id,
                                     onPin: { store.togglePin(c.id) }, onEdit: { store.startEditing(c) })
                            .onTapGesture { store.startEditing(c) }
                            .contextMenu { rowMenu(c) }
                    }
                }
                .padding(4)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
            }
            .scrollIndicators(.automatic)
            .frame(height: min(listHeight, 280))
            .background(card.fill(.background.opacity(0.6)))
            .overlay(card.strokeBorder(.primary.opacity(0.08)))
        }
    }

    @ViewBuilder
    private func rowMenu(_ c: Countdown) -> some View {
        Button(store.pinnedID == c.id ? "Unpin from Menu Bar" : "Pin to Menu Bar") { store.togglePin(c.id) }
        Button("Edit…") { store.startEditing(c) }
        Divider()
        Button("Delete", role: .destructive) { store.delete(c.id) }
    }

    private func pinButton(_ c: Countdown, pinned: Bool) -> some View {
        Button { store.togglePin(c.id) } label: {
            Image(systemName: pinned ? "pin.fill" : "pin")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(pinned ? AnyShapeStyle(c.tint.color) : AnyShapeStyle(.secondary))
                .frame(width: 28, height: 28)
                .contentShape(Circle())
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .help(pinned ? "Shown in the menu bar. Click to unpin" : "Show this one in the menu bar")
    }

    // MARK: - Empty + footer

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: store.filter == .upcoming ? "hourglass" : "checkmark.circle")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(.tint)
                .symbolEffect(.pulse, options: .repeating, isActive: store.filter == .upcoming)
            Text(store.filter == .upcoming ? "Nothing to count down to yet" : "No finished countdowns")
                .font(.system(size: 13, weight: .semibold))
            Text(store.filter == .upcoming ? "Add a trip, a deadline, a birthday or a quick timer." : "Countdowns that reach zero land here.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .background(card.fill(.background.opacity(0.6)))
        .overlay(card.strokeBorder(.primary.opacity(0.08)))
    }

    private var footer: some View {
        HStack(spacing: 8) {
            styleMenu
            Spacer(minLength: 0)
            quickTimerMenu
            Button {
                store.startNew()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus").font(.system(size: 10, weight: .bold))
                    Text("New countdown")
                }
                .font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(.glassProminent)
        }
    }

    private var styleMenu: some View {
        Menu {
            Picker("Menu bar", selection: $store.menuBarStyle) {
                ForEach(MenuBarStyle.allCases) { Label($0.label, systemImage: $0.symbol).tag($0) }
            }
            .pickerStyle(.inline)
            Divider()
            Button("Settings…", action: openSettings)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "menubar.rectangle")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tint)
                Text("Menu bar")
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 12)
            .frame(height: 28)
            .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .glassEffect(.regular.interactive(), in: .capsule)
        .help("What the menu bar shows")
    }

    private var quickTimerMenu: some View {
        Menu {
            ForEach([5, 10, 15, 25, 45, 60, 90], id: \.self) { minutes in
                Button(minutes < 60 ? "\(minutes) minutes" : minutes == 60 ? "1 hour" : "1½ hours") {
                    store.startNew(minutes: minutes)
                }
            }
        } label: {
            Image(systemName: "timer")
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 28, height: 28)
                .contentShape(Circle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .glassEffect(.regular.interactive(), in: .circle)
        .help("Quick timer")
    }

    private func circleButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .frame(width: 32, height: 32)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .help(help)
    }
}

/// One line in the list: emoji badge, title and date, time left.
struct CountdownRow: View {
    let countdown: Countdown
    let now: Date
    let pinned: Bool
    let onPin: () -> Void
    let onEdit: () -> Void
    @State private var hovering = false

    var body: some View {
        let c = countdown
        let done = c.isDone(now)
        HStack(spacing: 10) {
            Text(c.emoji)
                .font(.system(size: 16))
                .frame(width: 34, height: 34)
                .background(Circle().fill(c.tint.color.opacity(0.18)))
                .overlay(
                    Circle().trim(from: 0, to: done ? 1 : c.progress(now))
                        .stroke(c.tint.color, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                )
            VStack(alignment: .leading, spacing: 1) {
                Text(c.title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Text(done ? TimeText.ago(c.date, now: now).capitalizedFirst : TimeText.date(c.target(after: now)))
                    if c.repeatsYearly { Image(systemName: "repeat").font(.system(size: 9, weight: .bold)) }
                }
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 6)
            if hovering {
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Edit")
                .transition(.opacity)
            }
            if pinned || hovering {
                Button(action: onPin) {
                    Image(systemName: pinned ? "pin.fill" : "pin")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(pinned ? AnyShapeStyle(c.tint.color) : AnyShapeStyle(.tertiary))
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(pinned ? "Unpin from menu bar" : "Pin to menu bar")
                .transition(.opacity)
            }
            Text(done ? "Done" : TimeText.short(c.remaining(now)))
                .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(done ? AnyShapeStyle(.secondary) : AnyShapeStyle(c.tint.color))
                .contentTransition(.numericText(countsDown: true))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.primary.opacity(hovering ? 0.05 : 0)))
        .contentShape(Rectangle())
        .onHover { h in withAnimation(.smooth(duration: 0.15)) { hovering = h } }
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
