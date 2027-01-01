import Foundation
import Observation
import WoorisaiAPI

@MainActor @Observable
final class CalendarModel {
  enum DayPanel: Equatable { case hidden, compact, expanded }

  enum Upcoming: Equatable {
    case loading, empty, failed
    case event(CalendarEvent)
  }

  private let service: any CalendarServing
  private let timeZone: TimeZone
  private var calendar: Calendar
  private var loadTask: Task<Void, Never>?
  private var mutationTask: Task<Void, Never>?
  private var generation = 0
  private var sessionEpoch = 0
  private var upcomingGeneration = 0
  private(set) var upcoming: Upcoming = .loading
  private(set) var dayPanel: DayPanel = .hidden
  private(set) var externalSelectionRevision = 0
  private(set) var selectedDay: Date
  private(set) var displayedMonth: Date
  private(set) var events: [CalendarEvent] = []
  private(set) var isLoading = false
  private(set) var isMutating = false
  private(set) var saveRevision = 0
  private(set) var notice: String?
  private(set) var uncertainMutation = false
  private(set) var authenticationRequired = false
  private(set) var pendingDraft: CalendarEventDraft?
  var requiresNavigationProtection: Bool { isMutating || uncertainMutation }

  init(service: any CalendarServing, initialDate: Date = .now, timeZone: TimeZone = .current) {
    self.service = service; self.timeZone = timeZone
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    self.calendar = calendar
    selectedDay = calendar.startOfDay(for: initialDate)
    displayedMonth = calendar.dateInterval(of: .month, for: initialDate)!.start
  }

  var weekdaySymbols: [String] {
    let symbols = calendar.veryShortStandaloneWeekdaySymbols
    return (0..<7).map { symbols[(calendar.firstWeekday - 1 + $0) % 7] }
  }

  var leadingEmptyDays: Int {
    (calendar.component(.weekday, from: displayedMonth) - calendar.firstWeekday + 7) % 7
  }

  var days: [Date] {
    guard let interval = calendar.dateInterval(of: .month, for: displayedMonth) else { return [] }
    var days: [Date] = []
    var day = interval.start
    while day < interval.end {
      days.append(day)
      guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
      day = calendar.startOfDay(for: next)
    }
    return days
  }

  func events(on day: Date) -> [CalendarEvent] {
    return events.filter { overlaps($0, day: day) }
      .sorted { $0.startAt == $1.startAt ? $0.id < $1.id : $0.startAt < $1.startAt }
  }

  private func overlaps(_ event: CalendarEvent, day: Date) -> Bool {
    guard let interval = calendar.dateInterval(of: .day, for: day) else { return false }
    return event.startAt < interval.end && event.endAt > interval.start
  }

  func select(_ day: Date) { selectedDay = calendar.startOfDay(for: day) }

  func inspect(_ day: Date) {
    showDay(day)
    if dayPanel == .hidden { dayPanel = .compact }
  }

  func setDayPanel(_ panel: DayPanel) { dayPanel = panel }

  /// The home preview is independent of the month being browsed in the calendar tab.
  func refreshUpcoming(now: Date = .now) async {
    upcomingGeneration += 1
    let request = upcomingGeneration
    let today = calendar.startOfDay(for: now)
    guard let end = calendar.date(byAdding: .day, value: 30, to: today) else { return }
    do {
      let result = try await service.listCalendarEvents(range: utcRange(from: today, until: end))
      guard !Task.isCancelled, upcomingGeneration == request else { return }
      let next = result.filter { $0.endAt > now && $0.startAt < end }
        .min { ($0.startAt, $0.id) < ($1.startAt, $1.id) }
      upcoming = next.map(Upcoming.event) ?? .empty
    } catch {
      guard !Task.isCancelled, upcomingGeneration == request else { return }
      upcoming = .failed
      if (error as? WoorisaiAPIError) == .credentialRejected { authenticationRequired = true }
    }
  }

  func prepareNewEventToday(now: Date = .now) {
    externalSelectionRevision &+= 1
    showDay(now)
  }

  func reloadDay(_ day: Date) {
    let previousMonth = displayedMonth
    showDay(day)
    if displayedMonth == previousMonth { load() }
  }

  func openUpcoming(_ event: CalendarEvent, now: Date = .now) {
    externalSelectionRevision &+= 1
    let day = event.endAt > now ? max(event.startAt, now) : event.startAt
    let previousMonth = displayedMonth
    inspect(day)
    if displayedMonth == previousMonth { load() }
  }

  func changeMonth(by offset: Int) {
    guard let month = calendar.date(byAdding: .month, value: offset, to: displayedMonth) else { return }
    showDay(month)
    dayPanel = .hidden
  }

  func showDay(_ day: Date) {
    select(day)
    guard let month = calendar.dateInterval(of: .month, for: day)?.start,
          month != displayedMonth else { return }
    displayedMonth = month
    load()
  }

  func openEvent(id: Int64) {
    externalSelectionRevision &+= 1
    generation += 1
    let current = generation
    loadTask?.cancel()
    isLoading = true
    loadTask = Task {
      do {
        let event = try await service.getCalendarEvent(id: id)
        guard !Task.isCancelled, generation == current else { return }
        displayedMonth = calendar.dateInterval(of: .month, for: event.startAt)!.start
        selectedDay = calendar.startOfDay(for: event.startAt)
        dayPanel = .compact
        load()
      } catch {
        guard !Task.isCancelled, generation == current else { return }
        if (error as? WoorisaiAPIError) == .credentialRejected { authenticationRequired = true }
        load()
        notice = (error as? WoorisaiAPIError) == .notFound
          ? "삭제되었거나 없는 일정이에요." : "일정을 확인하지 못했어요."
      }
    }
  }

  func load() {
    generation += 1
    let current = generation
    loadTask?.cancel()
    guard let interval = calendar.dateInterval(of: .month, for: displayedMonth) else { return }
    let range = utcRange(from: interval.start, until: interval.end)
    isLoading = true; notice = nil
    loadTask = Task {
      do {
        let result = try await service.listCalendarEvents(range: range)
        guard !Task.isCancelled, generation == current else { return }
        events = result; isLoading = false
      } catch is CancellationError {
        if generation == current { isLoading = false }
      } catch {
        guard generation == current else { return }
        isLoading = false; notice = "일정을 불러오지 못했어요. 다시 시도해 주세요."
        if (error as? WoorisaiAPIError) == .credentialRejected { authenticationRequired = true }
      }
    }
  }

  private func utcRange(from start: Date, until end: Date) -> CalendarDateRange {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.timeZone = .gmt
    formatter.dateFormat = "yyyy-MM-dd"
    return CalendarDateRange(
      from: formatter.string(from: start),
      to: formatter.string(from: end.addingTimeInterval(-1))
    )
  }

  func create(_ draft: CalendarEventDraft) {
    mutate(draft: draft, keepSelectedDayIfVisible: false) { try await self.service.createCalendarEvent(draft) }
  }
  func update(_ event: CalendarEvent, draft: CalendarEventDraft, as slot: ParticipantSlot) {
    guard event.canEdit(as: slot) else { notice = "수정 권한이 없어요."; return }
    mutate(draft: draft, keepSelectedDayIfVisible: true) {
      try await self.service.updateCalendarEvent(id: event.id, draft: draft)
    }
  }
  func delete(_ event: CalendarEvent, as slot: ParticipantSlot) {
    guard event.canEdit(as: slot) else { notice = "삭제 권한이 없어요."; return }
    guard !isMutating, !uncertainMutation else { return }
    isMutating = true
    let epoch = sessionEpoch
    mutationTask = Task {
      do {
        try await service.deleteCalendarEvent(id: event.id)
        guard !Task.isCancelled, epoch == sessionEpoch else { return }
        events.removeAll { $0.id == event.id }; isMutating = false
        load()
      } catch {
        guard !Task.isCancelled, epoch == sessionEpoch else { return }
        isMutating = false
        if (error as? WoorisaiAPIError) == .credentialRejected { authenticationRequired = true }
        uncertainMutation = Self.isUncertain(error)
        notice = uncertainMutation ? "삭제 결과를 확인할 수 없어요. 재전송하지 말고 일정을 새로 확인해 주세요." : "삭제하지 못했어요. 다시 확인해 주세요."
      }
    }
  }
  private static func isUncertain(_ error: any Error) -> Bool {
    switch error as? WoorisaiAPIError {
    case .credentialMissing, .credentialRejected, .invalidRequest, .forbidden, .notFound,
      .conflict, .unsupportedMediaType, .untrustedOrigin:
      return false
    default:
      return true
    }
  }

  func abandonUncertainMutation() { uncertainMutation = false; pendingDraft = nil; notice = nil }

  func checkCalendarAfterUncertainSave() {
    guard uncertainMutation, let pendingDraft else { return }
    let day = pendingDraft.startAt
    abandonUncertainMutation()
    externalSelectionRevision &+= 1
    let priorMonth = displayedMonth
    showDay(day)
    dayPanel = .expanded
    if displayedMonth == priorMonth { load() }
  }

  func clear() {
    generation += 1; sessionEpoch += 1; loadTask?.cancel(); mutationTask?.cancel()
    upcomingGeneration += 1; upcoming = .loading
    dayPanel = .hidden
    events = []; notice = nil; pendingDraft = nil; uncertainMutation = false; authenticationRequired = false
    isLoading = false; isMutating = false
  }
  private func mutate(
    draft: CalendarEventDraft, keepSelectedDayIfVisible: Bool,
    action: @escaping @MainActor () async throws -> CalendarEvent
  ) {
    guard !isMutating, !uncertainMutation else { return }
    isMutating = true; pendingDraft = draft; notice = nil
    let epoch = sessionEpoch
    mutationTask = Task {
      do {
        let event = try await action()
        guard !Task.isCancelled, epoch == sessionEpoch else { return }
        events.removeAll { $0.id == event.id }; events.append(event)
        isMutating = false; pendingDraft = nil
        saveRevision &+= 1
        let priorMonth = displayedMonth
        if !keepSelectedDayIfVisible || !overlaps(event, day: selectedDay) {
          showDay(event.startAt)
        }
        dayPanel = .expanded
        if displayedMonth == priorMonth { load() }
      } catch {
        guard !Task.isCancelled, epoch == sessionEpoch else { return }
        isMutating = false
        if (error as? WoorisaiAPIError) == .credentialRejected { authenticationRequired = true }
        uncertainMutation = Self.isUncertain(error)
        if !uncertainMutation { pendingDraft = nil }
        notice = uncertainMutation ? "저장 결과를 확인할 수 없어요. 자동으로 다시 보내지 않아요." : "저장하지 못했어요. 입력을 확인해 주세요."
      }
    }
  }
}
