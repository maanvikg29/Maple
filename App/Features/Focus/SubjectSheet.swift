import SwiftUI
import MapleCore
import MapleDesign
import MapleServices

/// The subject sheet (F2 Study record), from the start screen's subject line, the receipt's, and a session's detail in
/// History.
///
/// - **Choosing:** "New subject" at the top takes a name (24 characters at most); adding it chooses it. At 8 subjects
///   the row reads "8 of 8 subjects". Under it are "No subject", then the member's subjects in their order, the current
///   one ticked. A tap chooses and closes the sheet.
/// - **Edit:** each name becomes a field (Return renames; a blank or taken name is put back), with a handle to reorder
///   and "Remove". A removed subject keeps its sessions in History and is no longer offered.
///
/// The sheet never ends or changes a session by itself: `onPick` gets the choice.
///
/// With the van it is drawn the van's way on its sky: the subjects in a drawn cream card (the chosen one on a gold
/// plate), "New subject" a cream plate, the name field drawn, and Edit and Done plates. Edit keeps the list, so its
/// rows still reorder.
struct SubjectSheet: View {
    /// The subject ticked as the sheet opens; nil for "No subject".
    let selected: UUID?
    /// A subject, or nil for "No subject". The sheet closes itself afterwards.
    let onPick: (UUID?) -> Void

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(SubjectStore.self) private var subjects

    @State private var isEditing = false
    /// The list's own edit mode, which shows the reorder handles; it follows `isEditing`.
    @State private var editMode = EditMode.inactive
    @State private var isAdding = false
    @State private var newName = ""
    /// Names being typed in Edit, by subject.
    @State private var drafts: [UUID: String] = [:]
    @State private var notice: String?
    @FocusState private var focus: Field?

    private enum Field: Hashable {
        case new
        case rename(UUID)
    }

    private var isVan: Bool { theme.look == .van }

    var body: some View {
        VStack(spacing: 0) {
            header
            if !isEditing {
                // Above the list, so the field is never under the keyboard however many subjects there are.
                newRow
                    .padding(.horizontal, theme.spacing.listMargin)
                if isVan {
                    Spacer().frame(height: theme.spacing.sm)
                } else {
                    divider
                }
            }
            if isVan && !isEditing {
                vanPickList
            } else {
                list
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        // The Focus tab's own dark, a little see-through, as the end sheet's (F1-35); the van's sky with the van.
        .presentationBackground {
            if isVan {
                VanPalette.sky
            } else {
                ZStack {
                    Rectangle().fill(.ultraThinMaterial)
                    theme.colors.background.opacity(0.78)
                }
            }
        }
        .modifier(VanChromeIf(isVan: isVan))
        .onAppear {
            // With no subjects yet the sheet is for making the first one.
            if subjects.active.isEmpty { startAdding() }
        }
    }

    private var list: some View {
        List {
            if isEditing {
                ForEach(subjects.active) { subject in editRow(subject) }
                    .onMove { subjects.move(fromOffsets: $0, toOffset: $1) }
                footnote(SubjectCopy.removedNote)
            } else {
                if let notice { footnote(notice) }
                if subjects.active.isEmpty {
                    footnote(SubjectCopy.hint)
                } else {
                    pickRow(SubjectCopy.noSubject, isSelected: selected == nil) { pick(nil) }
                    ForEach(subjects.active) { subject in
                        pickRow(subject.name, isSelected: selected == subject.id) { pick(subject.id) }
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.editMode, $editMode)
        .scrollDismissesKeyboard(.interactively)
        // The sheet already rises over the keyboard; the list mustn't make room for it a second time.
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    /// Choosing, with the van: "No subject" and the subjects in one drawn cream card, the chosen one on a gold plate.
    private var vanPickList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: theme.spacing.sm) {
                if let notice { vanFootnote(notice) }
                if subjects.active.isEmpty {
                    vanFootnote(SubjectCopy.hint)
                } else {
                    VStack(spacing: 2) {
                        vanPickRow(SubjectCopy.noSubject, isSelected: selected == nil) { pick(nil) }
                        ForEach(subjects.active) { subject in
                            vanPickRow(subject.name, isSelected: selected == subject.id) { pick(subject.id) }
                        }
                    }
                    .padding(.vertical, 4)
                    .vanCard(padding: 8)
                }
            }
            .padding(.horizontal, theme.spacing.listMargin)
            .padding(.bottom, theme.spacing.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    private func vanPickRow(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.system(.body, design: .rounded).weight(.bold))
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .heavy))
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(VanPalette.outline)
            .padding(.horizontal, 12)
            .frame(minHeight: theme.spacing.minimumHitTarget)
            .background {
                if isSelected {
                    Color.clear.vanInked(.roundedRect(radius: 16), fill: VanPalette.goldLight, lineWidth: 2.2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(VanPressStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func vanFootnote(_ text: String) -> some View {
        Text(text)
            .font(.system(.footnote, design: .rounded).weight(.semibold))
            .foregroundStyle(VanPalette.outline.opacity(0.75))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: theme.spacing.minimumHitTarget, alignment: .leading)
    }

    private var header: some View {
        HStack {
            Text(SubjectCopy.title)
                .font(MapleFont.sectionTitle)
                .foregroundStyle(theme.colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if !subjects.active.isEmpty {
                if isVan {
                    Button(isEditing ? SubjectCopy.done : SubjectCopy.edit) { toggleEditing() }
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(VanPalette.outline)
                        .modifier(VanPlate(fill: isEditing ? VanPalette.goldLight : VanPalette.cream))
                        .buttonStyle(VanPressStyle())
                } else {
                    TextLink(isEditing ? SubjectCopy.done : SubjectCopy.edit, chevron: false) { toggleEditing() }
                }
            }
        }
        .padding(.horizontal, theme.spacing.listMargin)
        .padding(.top, theme.spacing.xl)
        .padding(.bottom, theme.spacing.xs)
    }

    // MARK: Choosing

    private func pickRow(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(MapleFont.body)
                    .foregroundStyle(theme.colors.textPrimary)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(theme.colors.textPrimary)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: theme.spacing.minimumHitTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .row(theme)
    }

    @ViewBuilder
    private var newRow: some View {
        if isVan {
            vanNewRow
        } else if isAdding {
            HStack(spacing: theme.spacing.sm) {
                TextField(SubjectCopy.namePrompt, text: $newName)
                    .font(MapleFont.body)
                    .foregroundStyle(theme.colors.textPrimary)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .focused($focus, equals: .new)
                    .onChange(of: newName) { _, typed in
                        if typed.count > Subject.nameLimit { newName = String(typed.prefix(Subject.nameLimit)) }
                    }
                    .onSubmit(addNew)
                if Subject.normalizedName(newName) != nil {
                    TextLink(SubjectCopy.addButton, chevron: false, action: addNew)
                }
            }
            .frame(minHeight: theme.spacing.minimumHitTarget)
        } else if subjects.canAdd {
            Button(action: startAdding) {
                HStack(spacing: theme.spacing.xs) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .accessibilityHidden(true)
                    Text(SubjectCopy.new)
                        .font(MapleFont.body)
                }
                .foregroundStyle(theme.colors.textSecondary)
                .frame(maxWidth: .infinity, minHeight: theme.spacing.minimumHitTarget, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            Text(SubjectCopy.full)
                .font(MapleFont.footnote)
                .foregroundStyle(theme.colors.textSecondary)
                .frame(maxWidth: .infinity, minHeight: theme.spacing.minimumHitTarget, alignment: .leading)
        }
    }

    /// "New subject" with the van: a cream plate, or the name in a drawn field with a gold "Add" plate.
    @ViewBuilder
    private var vanNewRow: some View {
        if isAdding {
            HStack(spacing: theme.spacing.sm) {
                TextField(SubjectCopy.namePrompt, text: $newName)
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(VanPalette.outline)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .focused($focus, equals: .new)
                    .onChange(of: newName) { _, typed in
                        if typed.count > Subject.nameLimit { newName = String(typed.prefix(Subject.nameLimit)) }
                    }
                    .onSubmit(addNew)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 46)
                    .vanInked(.roundedRect(radius: 16), fill: VanPalette.face, lineWidth: 2.2)
                if Subject.normalizedName(newName) != nil {
                    Button(SubjectCopy.addButton, action: addNew)
                        .font(.system(.subheadline, design: .rounded).weight(.heavy))
                        .foregroundStyle(VanPalette.outline)
                        .modifier(VanPlate(fill: VanPalette.goldLight))
                        .buttonStyle(VanPressStyle())
                }
            }
            .padding(10)
            .vanInked(.roundedRect(radius: 22), fill: VanPalette.cream)
        } else if subjects.canAdd {
            Button(action: startAdding) {
                HStack(spacing: theme.spacing.xs) {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .heavy))
                        .accessibilityHidden(true)
                    Text(SubjectCopy.new)
                        .font(.system(.body, design: .rounded).weight(.bold))
                }
                .foregroundStyle(VanPalette.outline)
                .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                .modifier(VanPlate())
                .contentShape(Rectangle())
            }
            .buttonStyle(VanPressStyle())
        } else {
            vanFootnote(SubjectCopy.full)
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(theme.colors.divider)
            .frame(height: theme.elevation.hairlineWidth)
            .padding(.horizontal, theme.spacing.listMargin)
    }

    private func footnote(_ text: String) -> some View {
        Text(text)
            .font(MapleFont.footnote)
            .foregroundStyle(theme.colors.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: theme.spacing.minimumHitTarget, alignment: .leading)
            .row(theme, separator: false)
    }

    // MARK: Edit

    private func editRow(_ subject: Subject) -> some View {
        HStack(spacing: theme.spacing.sm) {
            TextField(SubjectCopy.namePrompt, text: draft(for: subject))
                .font(theme.look == .van ? .system(.body, design: .rounded).weight(.bold) : MapleFont.body)
                .foregroundStyle(theme.colors.textPrimary)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .focused($focus, equals: .rename(subject.id))
                .onSubmit { rename(subject) }
            Button(SubjectCopy.remove) { remove(subject) }
                .buttonStyle(.textLink(chevron: false))
                .accessibilityLabel("\(SubjectCopy.remove) \(subject.name)")
        }
        .frame(minHeight: theme.spacing.minimumHitTarget)
        // With the van each name is on its own drawn cream plate.
        .row(theme, separator: !isVan, plate: isVan)
    }

    private func draft(for subject: Subject) -> Binding<String> {
        Binding(
            get: { drafts[subject.id] ?? subject.name },
            set: { drafts[subject.id] = String($0.prefix(Subject.nameLimit)) }
        )
    }

    // MARK: Actions

    private func pick(_ subject: UUID?) {
        onPick(subject)
        dismiss()
    }

    private func startAdding() {
        isAdding = true
        notice = nil
        focus = .new
    }

    private func addNew() {
        guard Subject.normalizedName(newName) != nil else {
            isAdding = !subjects.active.isEmpty ? false : isAdding
            focus = nil
            return
        }
        switch subjects.add(newName) {
        case .added(let subject), .existing(let subject):
            pick(subject.id)
        case .full:
            notice = SubjectCopy.full
            isAdding = false
        case .blank:
            break
        case nil:
            notice = SubjectCopy.unavailable
        }
    }

    private func toggleEditing() {
        if isEditing { commitDrafts() }
        isEditing.toggle()
        withAnimation(theme.motion.press) { editMode = isEditing ? .active : .inactive }
        isAdding = false
        notice = nil
        focus = nil
    }

    /// Return on a name: kept when it is a real, free name; put back otherwise.
    private func rename(_ subject: Subject) {
        if let typed = drafts[subject.id] { subjects.rename(subject.id, to: typed) }
        drafts[subject.id] = nil
        focus = nil
    }

    /// Done: every name still being typed is kept as Return would keep it.
    private func commitDrafts() {
        for (id, typed) in drafts { subjects.rename(id, to: typed) }
        drafts = [:]
    }

    private func remove(_ subject: Subject) {
        drafts[subject.id] = nil
        subjects.remove(subject.id)
        if subjects.active.isEmpty {
            isEditing = false
            editMode = .inactive
            startAdding()
        }
    }
}

private extension View {
    /// A row of the sheet's list: clear, on the sheet's own background, with the theme's divider; or on a drawn cream
    /// `plate` (the van).
    func row(_ theme: Theme, separator: Bool = true, plate: Bool = false) -> some View {
        alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            .alignmentGuide(.listRowSeparatorTrailing) { $0[.trailing] }
            .listRowBackground(plate ? AnyView(SubjectPlate(margin: theme.spacing.listMargin)) : AnyView(Color.clear))
            .listRowInsets(EdgeInsets(top: 0, leading: theme.spacing.listMargin, bottom: 0, trailing: theme.spacing.listMargin))
            .listRowSeparatorTint(theme.colors.divider)
            .listRowSeparator(separator ? .visible : .hidden)
    }
}

/// A subject's drawn cream plate in Edit, with the van.
private struct SubjectPlate: View {
    let margin: CGFloat

    var body: some View {
        Color.clear
            .vanInked(.roundedRect(radius: 18), fill: VanPalette.cream, lineWidth: 2.2)
            .padding(.horizontal, margin - 8)
            .padding(.vertical, 3)
    }
}
