import SwiftUI

struct WeekView: View {
    @Environment(AppModel.self) private var model
    @State private var anchor = ""
    @State private var openDate: String?
    @State private var primed = false

    var body: some View {
        let week = weekInterval(containing: focus, timeZone: model.timeZone)
        ScrollView {
            VStack(spacing: 14) {
                weekCard(week)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
        }
        .swipeActionsContainer()
        .background(Flare.ground.ignoresSafeArea())
        .navigationTitle(Text(rangeTitle(week)).foregroundStyle(Flare.paper))
        .navigationSubtitle(Text(spentLine(week)).foregroundStyle(Flare.paper))
        .navigationBarTitleDisplayMode(.large)
        .jarNavigationChrome()
        .onAppear {
            guard !primed else { return }
            primed = true
            openDate = model.openDate
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { shift(-1) } label: { Image(systemName: "chevron.left").foregroundStyle(Flare.paper) }
                    .accessibilityLabel("Previous week")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { shift(1) } label: { Image(systemName: "chevron.right").foregroundStyle(Flare.paper) }
                    .accessibilityLabel("Next week")
            }
        }
    }

    private var focus: String { anchor.isEmpty ? model.openDate : anchor }

    private func spentLine(_ week: (start: String, end: String)) -> String {
        let days = daysFrom(week.start, until: addDays(week.end, 1, timeZone: model.timeZone), timeZone: model.timeZone)
        let total = model.snapshot.entries.reduce(0) { sum, entry in
            entry.kind == "jar" && days.contains(entry.day) ? sum + entry.amount : sum
        }
        return "\(formatCents(total)) spent"
    }

    private func shift(_ delta: Int) {
        let start = weekInterval(containing: focus, timeZone: model.timeZone).start
        anchor = addDays(start, delta * 7, timeZone: model.timeZone)
        let week = weekInterval(containing: anchor, timeZone: model.timeZone)
        let days = daysFrom(week.start, until: addDays(week.end, 1, timeZone: model.timeZone), timeZone: model.timeZone)
        openDate = days.contains(model.openDate) ? model.openDate : nil
    }

    private func weekCard(_ week: (start: String, end: String)) -> some View {
        let days = daysFrom(week.start, until: addDays(week.end, 1, timeZone: model.timeZone), timeZone: model.timeZone)
        let jarEntries = model.snapshot.entries.filter { $0.kind == "jar" && days.contains($0.day) }
        let outside = model.snapshot.entries.filter { $0.kind == "outside" && days.contains($0.day) }
        let outsideTotal = outside.reduce(0) { $0 + $1.amount }
        let spent = jarEntries.reduce(0) { $0 + $1.amount }
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    if spent > 0 {
                        Text("\(formatCents(spent)) spent")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Flare.paper)
                    }
                    Text(jarNote(days: days, jarEntries: jarEntries))
                        .font(.subheadline)
                        .foregroundStyle(jarEntries.isEmpty ? Flare.muted : Flare.paper)
                    if outsideTotal > 0 {
                        Text("Outside \(formatCents(outsideTotal))")
                            .font(.subheadline)
                            .foregroundStyle(Flare.muted)
                    }
                }
                Spacer()
                heads(jarEntries)
            }
            VStack(spacing: 0) {
                ForEach(days, id: \.self) { day in
                    let entries = jarEntries.filter { $0.day == day }
                    dayRow(day, entries: entries)
                    if openDate == day {
                        dayDetail(day)
                    }
                }
            }
        }
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    @ViewBuilder private func heads(_ entries: [Entry]) -> some View {
        let sums = Dictionary(grouping: entries, by: \.personID).mapValues { $0.reduce(0) { $0 + $1.amount } }
        let ranked = sums.sorted { $0.value > $1.value }
        if let first = ranked.first, let person = model.snapshot.people.first(where: { $0.id == first.key }) {
            let trailing = ranked.dropFirst().first
            let second = trailing.flatMap { pair in model.snapshot.people.first { $0.id == pair.key } }
            let tie = second != nil && trailing?.value == first.value
            HStack(alignment: .bottom, spacing: 10) {
                if let second, !tie {
                    PersonSticker(sticker: second.sticker, name: second.displayName, size: 48)
                }
                PersonSticker(sticker: person.sticker, name: person.displayName, size: tie ? 64 : 76)
                if tie, let second {
                    PersonSticker(sticker: second.sticker, name: second.displayName, size: 64)
                }
            }
        }
    }

    private func dayRow(_ day: String, entries: [Entry]) -> some View {
        let editable = canEditJarDay(day, open: model.openDate)
        let open = openDate == day
        let spent = entries.reduce(0) { $0 + $1.amount }
        let person = model.snapshot.people.first { $0.id == leaderID(entries) }
        return HStack(spacing: 12) {
            Button {
                guard editable else { return }
                openDate = open ? nil : day
            } label: {
                HStack(spacing: 12) {
                    Text(dayTitle(day))
                        .font(.body.weight(open ? .semibold : .regular))
                        .foregroundStyle(editable ? Flare.paper : Flare.muted)
                    Spacer(minLength: 8)
                    if spent > 0 {
                        Text(formatCents(spent))
                            .foregroundStyle(Flare.paper)
                            .lineLimit(1)
                    }
                    if let person {
                        PersonSticker(sticker: person.sticker, name: person.displayName, size: 28)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!editable)
            .accessibilityLabel(spent > 0 ? "\(dayTitle(day)), \(formatCents(spent)) spent" : "\(dayTitle(day)), nothing logged")
            if open && editable {
                Button { model.openAdd(on: day) } label: {
                    Image(systemName: "plus")
                        .font(.body.weight(.bold))
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel("Add something")
            }
        }
        .padding(.vertical, 6)
    }

    private func dayDetail(_ day: String) -> some View {
        let jar = model.snapshot.entries.filter { $0.day == day && ($0.kind == "jar" || $0.kind == "in") }
        let outside = model.snapshot.entries.filter { $0.day == day && $0.kind == "outside" }
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(jar) { entry in
                let person = model.snapshot.people.first { $0.id == entry.personID }
                let category = model.snapshot.categories.first { $0.id == entry.categoryID }
                HStack(spacing: 8) {
                    if let person {
                        PersonSticker(sticker: person.sticker, name: person.displayName, size: 32)
                    } else {
                        CustomSeal(name: "").frame(width: 32, height: 32)
                    }
                    CategoryMark(builtIn: category?.builtIn, name: category?.name ?? "", size: 22)
                    VStack(alignment: .leading) {
                        Text(person?.displayName ?? "").foregroundStyle(Flare.paper).lineLimit(1)
                        Text(entry.kind == "in" ? "Into the jar" : (category?.name ?? "")).font(.caption).foregroundStyle(Flare.muted).lineLimit(1)
                        if let note = entry.note, !note.isEmpty {
                            Text(note).font(.caption).foregroundStyle(Flare.muted).lineLimit(2)
                        }
                    }
                    Spacer(minLength: 8)
                    if let photo = entry.photo { PurchaseSticker(data: photo, side: 40) }
                    Text(entry.kind == "in" ? "+\(formatCents(entry.amount))" : formatCents(entry.amount)).foregroundStyle(Flare.paper).lineLimit(1).layoutPriority(1)
                }
                .contextMenu {
                    Button("Change amount") { model.editEntryID = entry.id }
                    Button("Delete", role: .destructive) { model.deleteEntry(entry.id) }
                }
                .swipeActions {
                    Button("Delete", role: .destructive) { model.deleteEntry(entry.id) }
                }
            }
            if jar.isEmpty {
                Text("Nothing logged").font(.subheadline).foregroundStyle(Flare.muted)
            }
            ForEach(outside) { entry in
                HStack {
                    VStack(alignment: .leading) {
                        Text("Outside").foregroundStyle(Flare.muted)
                        Text(Chip(rawValue: entry.chip ?? "")?.title ?? "").font(.caption).foregroundStyle(Flare.muted)
                    }
                    Spacer()
                    Text(formatCents(entry.amount)).foregroundStyle(Flare.muted)
                }
            }
        }
    }

    private func jarNote(days: [String], jarEntries: [Entry]) -> String {
        if jarEntries.isEmpty { return "Nothing logged" }
        let open = model.openDate
        if let last = days.last, !countsTowardJar(min(last, open)) { return "Bonus round, not counted in the jar" }
        if days.contains(open), model.snapshot.days.first(where: { $0.date == open })?.settled != true {
            let settled = model.settledScore
            let projected = project(jar: settled.jar, debt: settled.debt, cap: model.todayCap, spent: model.todaySpent, added: model.jarAdded(open))
            if projected.jar > settled.jar {
                return "\(formatCents(projected.jar - settled.jar)) still to shove in · \(formatCents(settled.jar)) in the jar"
            }
            return "\(formatCents(settled.jar)) in the jar"
        }
        let settled = model.bankedDays().map { (date: $0.date, cap: $0.cap, spent: model.jarSpent($0.date), added: model.jarAdded($0.date)) }
        let score = scoreThrough(days.last ?? open, days: settled)
        if score.debt > 0 { return "Jar ended \(formatCents(score.debt)) in the hole" }
        return "\(formatCents(score.jar)) in the jar"
    }

    private func leaderID(_ entries: [Entry]) -> String? {
        Dictionary(grouping: entries, by: \.personID).mapValues { $0.reduce(0) { $0 + $1.amount } }.max { $0.value < $1.value }?.key
    }

    private func dayTitle(_ day: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = model.timeZone
        formatter.dateFormat = "EEE d"
        return formatter.string(from: date(from: day, timeZone: model.timeZone) ?? Date())
    }

    private func rangeTitle(_ week: (start: String, end: String)) -> String {
        weekRangeTitle(start: week.start, end: week.end, timeZone: model.timeZone)
    }
}
