import SwiftUI
import WoorisaiAPI

// The form shows an inclusive final day; the API stores an exclusive end instant.
enum CalendarEditorDates {
  static func endAfterStartChange(_ start: Date, previousEnd: Date, allDay: Bool, calendar: Calendar) -> Date {
    guard !allDay else { return previousEnd }
    return calendar.date(byAdding: .hour, value: 1, to: start) ?? start.addingTimeInterval(3600)
  }

  static func displayedEnd(_ storedEnd: Date, allDay: Bool, calendar: Calendar) -> Date {
    guard allDay else { return storedEnd }
    return calendar.date(byAdding: .day, value: -1, to: storedEnd) ?? storedEnd
  }

  static func exclusiveEnd(_ displayedEnd: Date, allDay: Bool, calendar: Calendar) -> Date {
    guard allDay else { return displayedEnd }
    let start = calendar.startOfDay(for: displayedEnd)
    return calendar.date(byAdding: .day, value: 1, to: start) ?? displayedEnd
  }
}

struct CalendarView: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @State var model: CalendarModel
  let participant: AuthenticatedParticipant
  @State private var detailID: Int64?
  @State private var editor: CalendarEvent?
  @Binding var creating: Bool
  @State private var deleting: CalendarEvent?
  @State private var monthDirection: CGFloat = 1
  @State private var dayRowsHeight: CGFloat?

  var body: some View {
    NavigationStack {
      GeometryReader { geometry in
        ScrollView {
          VStack(alignment: .leading, spacing: WoorisaiSpacing.regular) {
            monthCard(rowHeight: monthRowHeight(in: geometry.size.height))
            if model.dayPanel == .hidden { calendarStatus }
          }
          .frame(maxWidth: 680)
          .padding(.horizontal, WoorisaiSpacing.small)
          .padding(.vertical, WoorisaiSpacing.small)
          .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
          if model.dayPanel != .hidden {
            dayPanel(maximumListHeight: geometry.size.height * 0.34)
              .transition(reduceMotion ? .identity : .move(edge: .bottom).combined(with: .opacity))
          }
        }
      }
      .background(WoorisaiColor.Bg.layerBasement.ignoresSafeArea())
      .toolbar(.hidden, for: .navigationBar)
      .navigationDestination(item: $detailID) { id in
        eventDetail(id)
          .toolbar(.visible, for: .navigationBar)
          .navigationBarTitleDisplayMode(.inline)
      }
      .task { if !model.isLoading && model.events.isEmpty { model.load() } }
    }
    .sheet(isPresented: $creating) {
      CalendarEditor(model: model, event: nil, participant: participant)
    }
    .sheet(item: $editor) { event in
      CalendarEditor(model: model, event: event, participant: participant)
    }
    .onChange(of: model.externalSelectionRevision) { _, _ in detailID = nil }
    .onChange(of: model.events.map(\.id)) { _, ids in
      if let detailID, !ids.contains(detailID) { self.detailID = nil }
    }
  }

  @ViewBuilder
  private var calendarStatus: some View {
    if model.isLoading { ProgressView("일정을 불러오는 중이에요") }
    if let notice = model.notice {
      Text(notice).foregroundStyle(WoorisaiColor.Fg.critical)
      Button("다시 불러오기") { model.load() }
    }
    if model.uncertainMutation, !creating, editor == nil {
      Button("재전송 없이 초안 정리") { model.abandonUncertainMutation() }
    }
  }

  private var createButton: some View {
    Button { creating = true } label: {
      Image(systemName: "plus")
        .font(.body.weight(.semibold))
        .frame(width: WoorisaiControlMetric.minimumTapTarget, height: WoorisaiControlMetric.minimumTapTarget)
        .contentShape(Rectangle())
    }
    .accessibilityLabel("일정 추가")
    .accessibilityIdentifier("calendar.create")
    .disabled(model.requiresNavigationProtection)
  }

  private func dayPanel(maximumListHeight: CGFloat) -> some View {
    let events = model.events(on: model.selectedDay)
    let expanded = model.dayPanel == .expanded
    return VStack(alignment: .leading, spacing: WoorisaiSpacing.xSmall) {
      disclosure(eventCount: events.count, expanded: expanded)
      if model.notice != nil || model.uncertainMutation {
        calendarStatus
      } else if model.isLoading && events.isEmpty {
        ProgressView("선택한 날 확인 중")
          .font(.subheadline)
      } else if events.isEmpty {
        emptyDayCard
      } else if expanded {
        ScrollView {
          dayEventRows(events)
            .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { height in
              dayRowsHeight = height
            }
        }
        .frame(height: min(dayRowsHeight ?? maximumListHeight, maximumListHeight))
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
      } else if let first = events.first {
        eventRow(first)
      }
    }
    .padding(.horizontal, WoorisaiSpacing.screenGutter)
    .padding(.bottom, WoorisaiSpacing.small)
    .frame(maxWidth: 680)
    .frame(maxWidth: .infinity, alignment: .center)
    .background(WoorisaiColor.Bg.layerDefault)
    .overlay(alignment: .top) { Divider().accessibilityHidden(true) }
  }

  private func dayEventRows(_ events: [CalendarEvent]) -> some View {
    VStack(spacing: 0) {
      ForEach(events) { event in
        eventRow(event)
        if event.id != events.last?.id { Divider() }
      }
    }
  }

  private func disclosure(eventCount: Int, expanded: Bool) -> some View {
    Button {
      setPanel(expanded ? .compact : .expanded)
    } label: {
      VStack(spacing: WoorisaiSpacing.xSmall) {
        Capsule().fill(WoorisaiColor.Fg.neutralMuted.opacity(0.5))
          .frame(width: 32, height: 4)
          .accessibilityHidden(true)
        HStack(alignment: .firstTextBaseline, spacing: WoorisaiSpacing.small) {
          Text(model.selectedDay, format: .dateTime.month().day().weekday(.wide))
            .font(.headline)
          if !model.isLoading && model.notice == nil {
            Text("\(eventCount)건").font(.subheadline).foregroundStyle(WoorisaiColor.Fg.neutralMuted)
          }
          Spacer(minLength: 0)
          Image(systemName: expanded ? "chevron.down" : "chevron.up")
            .font(.caption.weight(.semibold)).accessibilityHidden(true)
        }
      }
      .padding(.top, WoorisaiSpacing.small)
      .frame(minHeight: WoorisaiControlMetric.minimumTapTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityValue(expanded ? "펼쳐짐" : "접힘")
    .accessibilityHint(expanded ? "선택한 날 일정을 접습니다." : "선택한 날 일정을 펼칩니다.")
    .accessibilityIdentifier("calendar.day.disclosure")
    .simultaneousGesture(DragGesture(minimumDistance: 15).onEnded { value in
      let delta = value.translation
      guard abs(delta.height) > abs(delta.width), abs(delta.height) >= 25 else { return }
      if delta.height < 0 { setPanel(.expanded) }
      else { setPanel(expanded ? .compact : .hidden) }
    })
    .accessibilityAction(named: Text("미리보기 닫기")) { setPanel(.hidden) }
  }

  private func setPanel(_ panel: CalendarModel.DayPanel) {
    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) { model.setDayPanel(panel) }
  }

  private func inspect(_ day: Date) {
    if model.dayPanel == .hidden {
      withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) { model.inspect(day) }
    } else {
      model.inspect(day)
    }
  }

  private func eventRow(_ event: CalendarEvent) -> some View {
    Button { detailID = event.id } label: {
      HStack(spacing: WoorisaiSpacing.medium) {
        VStack(alignment: .leading, spacing: WoorisaiSpacing.xSmall) {
          Text(event.title).font(.body.weight(.semibold)).foregroundStyle(WoorisaiColor.Fg.neutral)
            .lineLimit(model.dayPanel == .compact ? 1 : nil)
          Text("\(eventTime(event)) · \(eventKind(event))")
            .font(.footnote).foregroundStyle(WoorisaiColor.Fg.neutralMuted)
            .lineLimit(model.dayPanel == .compact ? 1 : nil)
        }
        Spacer(minLength: 0)
        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).accessibilityHidden(true)
      }
      .padding(.vertical, WoorisaiSpacing.xSmall)
      .frame(minHeight: WoorisaiControlMetric.minimumTapTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("calendar.event.\(event.id)")
  }

  @ViewBuilder
  private func eventDetail(_ id: Int64) -> some View {
    if let event = model.events.first(where: { $0.id == id }) {
      List {
        Section {
          LabeledContent("시작", value: event.startAt.formatted(date: .abbreviated, time: event.allDay ? .omitted : .shortened))
          let end = CalendarEditorDates.displayedEnd(event.endAt, allDay: event.allDay, calendar: .current)
          LabeledContent("종료", value: end.formatted(date: .abbreviated, time: event.allDay ? .omitted : .shortened))
          LabeledContent("구분", value: eventKind(event))
          LabeledContent("작성자", value: event.author.displayName)
        }
        if let note = event.note, !note.isEmpty {
          Section("메모") { Text(note) }
        }
        if event.canEdit(as: participant.slot) {
          Section {
            Button("일정 삭제", role: .destructive) { deleting = event }
              .disabled(model.requiresNavigationProtection)
          }
        }
        if model.notice != nil || model.uncertainMutation {
          Section { calendarStatus }
        }
      }
      .navigationTitle(event.title)
      .accessibilityIdentifier("calendar.event.detail")
      .alert("일정을 삭제할까요?", isPresented: Binding(
        get: { deleting != nil }, set: { if !$0 { deleting = nil } }
      ), presenting: deleting) { target in
        Button("취소", role: .cancel) {}
        Button("삭제", role: .destructive) { model.delete(target, as: participant.slot) }
      } message: { target in
        Text("‘\(target.title)’ 일정이 두 사람의 캘린더에서 사라져요.")
      }
      .toolbar {
        if event.canEdit(as: participant.slot) {
          ToolbarItem(placement: .topBarTrailing) {
            Button("편집") { editor = event }
              .disabled(model.requiresNavigationProtection)
              .accessibilityIdentifier("calendar.event.edit")
          }
        }
      }
    } else {
      ContentUnavailableView("일정을 찾을 수 없어요", systemImage: "calendar")
    }
  }

  private func eventTime(_ event: CalendarEvent) -> String {
    if event.allDay { return "종일" }
    if event.startAt < model.selectedDay {
      return "\(event.startAt.formatted(.dateTime.month().day()))부터"
    }
    return event.startAt.formatted(date: .omitted, time: .shortened)
  }

  private func eventKind(_ event: CalendarEvent) -> String {
    if event.kind == .ours { return "우리 일정" }
    return event.author.slot == participant.slot ? "내 일정" : "상대 일정"
  }

  private func monthRowHeight(in height: CGFloat) -> CGFloat {
    let weeks = max(1, (model.leadingEmptyDays + model.days.count + 6) / 7)
    let reserved: CGFloat = model.dayPanel == .hidden ? 108 : 244
    let maximum: CGFloat = dynamicTypeSize.isAccessibilitySize ? 80 : 112
    return max(44, min(maximum, (height - reserved) / CGFloat(weeks)))
  }

  private func monthCard(rowHeight: CGFloat) -> some View {
    VStack(spacing: WoorisaiSpacing.xSmall) {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 0) {
          monthLabel.fixedSize(horizontal: true, vertical: false)
          Spacer(minLength: WoorisaiSpacing.small)
          monthControls.fixedSize(horizontal: true, vertical: false)
        }
        VStack(alignment: .leading, spacing: 0) {
          monthLabel
          monthControls
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(.leading, WoorisaiSpacing.small)
      ZStack(alignment: .top) {
        monthGrid(rowHeight: rowHeight)
          // Seven fixed-width columns still need a gap between neighboring numerals.
          // The selected day's panel and detail keep the full Dynamic Type size.
          .dynamicTypeSize(...DynamicTypeSize.accessibility1)
          .id(model.displayedMonth)
          .transition(reduceMotion ? .identity : .asymmetric(
            insertion: .offset(x: 56 * monthDirection).combined(with: .opacity),
            removal: .opacity
          ))
      }
      .clipped()
      .animation(reduceMotion ? nil : .easeOut(duration: 0.23), value: model.displayedMonth)

    }
    .contentShape(Rectangle())
    .simultaneousGesture(DragGesture(minimumDistance: 18).onEnded { value in
      let delta = value.translation
      guard abs(delta.width) >= 44, abs(delta.width) > abs(delta.height) * 1.5 else { return }
      changeMonth(by: delta.width < 0 ? 1 : -1)
    })
  }

  private var monthLabel: some View {
    Text(model.displayedMonth, format: .dateTime.year().month(.wide))
      .font(.title3.bold())
      .accessibilityAddTraits(.isHeader)
      .accessibilityIdentifier("calendar.month")
  }

  private var monthControls: some View {
    HStack(spacing: 0) {
      monthArrow(-1, symbol: "chevron.left", label: "이전 달")
      Button("오늘") { goToToday() }
        .font(.subheadline.weight(.semibold))
        .frame(minWidth: WoorisaiControlMetric.minimumTapTarget, minHeight: WoorisaiControlMetric.minimumTapTarget)
        .accessibilityIdentifier("calendar.today")
      monthArrow(1, symbol: "chevron.right", label: "다음 달")
      createButton
    }
  }

  private func monthGrid(rowHeight: CGFloat) -> some View {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 2) {
      ForEach(0..<7, id: \.self) { index in
        Text(model.weekdaySymbols[index])
          .font(.caption.weight(.semibold))
          .foregroundStyle(.secondary)
      }
      ForEach(0..<model.leadingEmptyDays, id: \.self) { _ in
        Color.clear.frame(height: rowHeight)
          .accessibilityHidden(true)
      }
      ForEach(model.days, id: \.self) { day in
        let selected = day == model.selectedDay
        let today = Calendar.current.isDateInToday(day)
        let events = model.events(on: day)
        let eventCount = events.count
        Button { inspect(day) } label: {
          VStack(spacing: 2) {
            Text(day, format: .dateTime.day())
              .font(.subheadline.weight(selected || today ? .bold : .regular))
              .minimumScaleFactor(0.65)
              .lineLimit(1)
            Text(dayPreview(events))
              .font(.caption2.weight(.semibold))
              .foregroundStyle(WoorisaiColor.Fg.brand)
              .minimumScaleFactor(0.55)
              .lineLimit(1)
              .accessibilityHidden(true)
          }
          .foregroundStyle(today && !selected ? Color.accentColor : Color.primary)
          .frame(maxWidth: .infinity, minHeight: rowHeight)
          .background(selected ? WoorisaiColor.Bg.selected : .clear, in: RoundedRectangle(cornerRadius: WoorisaiRadius.small))
          .overlay {
            if today {
              RoundedRectangle(cornerRadius: WoorisaiRadius.small).strokeBorder(WoorisaiColor.Fg.brand)
            }
          }
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
        .accessibilityValue([today ? "오늘" : nil, eventCount > 0 ? "일정 \(eventCount)개" : nil].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("calendar.day.cell.\(day.timeIntervalSinceReferenceDate)")
      }
    }
  }

  private func dayPreview(_ events: [CalendarEvent]) -> String {
    guard let first = events.first else { return " " }
    if dynamicTypeSize >= .xxxLarge || events.count > 1 { return "\(events.count)건" }
    return first.title
  }

  private var emptyDayCard: some View {
    Button { creating = true } label: {
      Label("일정 없음 · 이날에 추가", systemImage: "calendar.badge.plus")
        .font(.subheadline.weight(.semibold))
        .frame(maxWidth: .infinity, minHeight: WoorisaiControlMetric.minimumTapTarget, alignment: .leading)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .foregroundStyle(WoorisaiColor.Fg.brand)
    .accessibilityIdentifier("calendar.empty.add")
    .disabled(model.requiresNavigationProtection)
  }

  private func monthArrow(_ offset: Int, symbol: String, label: String) -> some View {
    Button { changeMonth(by: offset) } label: {
      Image(systemName: symbol)
        .font(.subheadline.weight(.semibold))
        .frame(width: WoorisaiControlMetric.minimumTapTarget, height: WoorisaiControlMetric.minimumTapTarget)
        .contentShape(Rectangle())
    }
    .accessibilityLabel(label)
  }

  private func changeMonth(by offset: Int) {
    monthDirection = offset > 0 ? 1 : -1
    model.changeMonth(by: offset)
  }

  private func goToToday() {
    let today = Date.now
    monthDirection = today < model.displayedMonth ? -1 : 1
    inspect(today)
  }
}

private struct CalendarEditor: View {
  private struct Fields: Equatable {
    var title: String
    var startAt: Date
    var endAt: Date
    var allDay: Bool
    var note: String
    var kind: CalendarEventKind
  }

  @Environment(\.dismiss) private var dismiss
  let model: CalendarModel
  let event: CalendarEvent?
  let participant: AuthenticatedParticipant
  @State private var originalFields: Fields
  @State private var fields: Fields
  @State private var showsMissingTitle = false
  @State private var confirmsDiscard = false
  @State private var confirmsCheckAfterUncertainSave = false
  @State private var inspecting = false
  @State private var error: String?
  @FocusState private var titleFocused: Bool

  init(model: CalendarModel, event: CalendarEvent?, participant: AuthenticatedParticipant) {
    self.model = model; self.event = event; self.participant = participant
    let start = event?.startAt ?? model.selectedDay.addingTimeInterval(12 * 3600)
    let initial = Fields(
      title: event?.title ?? "", startAt: start,
      endAt: event.map {
        CalendarEditorDates.displayedEnd($0.endAt, allDay: $0.allDay, calendar: .current)
      } ?? start.addingTimeInterval(3600),
      allDay: event?.allDay ?? false, note: event?.note ?? "", kind: event?.kind ?? .ours
    )
    _fields = State(initialValue: initial)
    _originalFields = State(initialValue: initial)
  }

  private var isDirty: Bool { fields != originalFields }

  var body: some View {
    NavigationStack {
      Form {
        if model.uncertainMutation, let draft = model.pendingDraft {
          inspection(for: draft)
        }
        Group {
          TextField("제목", text: $fields.title)
            .focused($titleFocused)
            .accessibilityIdentifier("calendar.title")
            .onChange(of: fields.title) { _, _ in
              if !isTitleBlank { showsMissingTitle = false }
            }
          if showsMissingTitle {
            Text("일정 제목을 입력해 주세요.")
              .font(.footnote)
              .foregroundStyle(WoorisaiColor.Fg.critical)
          }
          Picker("구분", selection: $fields.kind) {
            ForEach(CalendarEventKind.allCases, id: \.self) { value in
              Text(value.label).tag(value)
            }
          }
          Toggle("종일", isOn: $fields.allDay)
            .onChange(of: fields.allDay) { _, isAllDay in
              // A single all-day display date can become equal start/end instants in timed mode.
              if !isAllDay, fields.endAt <= fields.startAt {
                fields.endAt = CalendarEditorDates.endAfterStartChange(
                  fields.startAt, previousEnd: fields.endAt, allDay: false, calendar: .current
                )
                error = nil
              }
            }
          DatePicker("시작", selection: $fields.startAt, displayedComponents: fields.allDay ? [.date] : [.date, .hourAndMinute])
            .onChange(of: fields.startAt) { _, newStart in
              fields.endAt = CalendarEditorDates.endAfterStartChange(newStart, previousEnd: fields.endAt, allDay: fields.allDay, calendar: .current)
            }
          DatePicker("종료", selection: $fields.endAt, displayedComponents: fields.allDay ? [.date] : [.date, .hourAndMinute])
          TextField("메모", text: $fields.note, axis: .vertical)
        }
        .disabled(model.requiresNavigationProtection)
        if !model.uncertainMutation, let error {
          Text(error).foregroundStyle(.red)
        }
      }
      .safeAreaInset(edge: .top, spacing: 0) {
        if model.isMutating || model.uncertainMutation {
          VStack(alignment: .leading, spacing: WoorisaiSpacing.small) {
            if model.isMutating {
              ProgressView("일정을 저장하는 중이에요")
            } else {
              Text("저장 결과를 확인할 수 없어요.")
              Button("다시 보내지 않고 일정 확인") { confirmsCheckAfterUncertainSave = true }
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, WoorisaiSpacing.screenGutter)
          .padding(.vertical, WoorisaiSpacing.small)
          .background(WoorisaiColor.Bg.layerDefault)
          .overlay(alignment: .bottom) { Divider().accessibilityHidden(true) }
        }
      }
      .navigationTitle(event == nil ? "일정 추가" : "일정 수정")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("닫기") {
            if isDirty { confirmsDiscard = true } else { dismiss() }
          }
          .disabled(model.requiresNavigationProtection)
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("저장") { save() }
            .accessibilityIdentifier("calendar.save")
            .disabled(model.isMutating || model.uncertainMutation)
        }
      }
      .interactiveDismissDisabled(isDirty || model.requiresNavigationProtection)
      .alert("작성 중인 일정을 버릴까요?", isPresented: $confirmsDiscard) {
        Button("계속 작성", role: .cancel) {}
        Button("변경사항 버리기", role: .destructive) { dismiss() }
      } message: {
        Text("저장하지 않은 변경사항이 사라져요.")
      }
      .alert("초안을 닫고 캘린더를 확인할까요?", isPresented: $confirmsCheckAfterUncertainSave) {
        Button("초안 유지", role: .cancel) {}
        Button("초안 닫고 확인", role: .destructive) {
          model.checkCalendarAfterUncertainSave()
          dismiss()
        }
      } message: {
        Text("초안은 사라지고 작성한 날짜의 일정을 다시 불러와요. 저장 요청을 다시 보내지 않아요.")
      }
      .onChange(of: model.saveRevision) { dismiss() }
      .onChange(of: model.notice) { error = model.notice }
    }
  }

  private func inspection(for draft: CalendarEventDraft) -> some View {
    Section {
      Button("서버 일정 확인") {
        inspecting = true
        model.reloadDay(draft.startAt)
      }
      .accessibilityIdentifier("calendar.inspect")
      .disabled(model.isLoading)
      if inspecting {
        if model.isLoading { ProgressView("확인 중") }
        else if model.notice != nil { Text("확인하지 못했어요. 다시 확인해 주세요.") }
        else if model.events.contains(where: { candidate in
          (event.map { $0.id == candidate.id } ?? (candidate.author.slot == participant.slot))
            && candidate.title == draft.title && candidate.startAt == draft.startAt
            && candidate.endAt == draft.endAt && candidate.kind == draft.kind
            && candidate.note == draft.note && candidate.allDay == draft.allDay
        }) {
          Text("같은 내용의 일정이 있어요. 다시 등록하지 말고 목록을 확인해 주세요.")
            .accessibilityIdentifier("calendar.match")
        } else { Text("일치하는 일정을 찾지 못했어요. 저장 여부는 아직 알 수 없어요.") }
      }
    }
  }

  private var isTitleBlank: Bool {
    fields.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  private func save() {
    guard !isTitleBlank else {
      error = nil
      showsMissingTitle = true
      titleFocused = true
      return
    }
    do {
      let end = CalendarEditorDates.exclusiveEnd(fields.endAt, allDay: fields.allDay, calendar: .current)
      let start = fields.allDay ? Calendar.current.startOfDay(for: fields.startAt) : fields.startAt
      let draft = try CalendarEventDraft(title: fields.title, startAt: start, endAt: end, allDay: fields.allDay, note: fields.note.isEmpty ? nil : fields.note, kind: fields.kind)
      titleFocused = false
      error = nil
      if let event { model.update(event, draft: draft, as: participant.slot) }
      else { model.create(draft) }
    } catch { self.error = "제목과 시작·종료 시각을 확인해 주세요." }
  }
}
