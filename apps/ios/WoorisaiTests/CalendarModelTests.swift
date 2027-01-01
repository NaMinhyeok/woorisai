import Foundation
import Testing
import WoorisaiAPI

@testable import Woorisai

@MainActor
struct CalendarModelTests {
  @Test
  func homeCreationResetsPreviousMonthToLocalToday() {
    let model = CalendarModel(service: CalendarServiceStub(), initialDate: date("2026-11-01T00:00:00Z"), timeZone: .gmt)
    model.prepareNewEventToday(now: date("2027-01-02T18:00:00Z"))
    #expect(model.selectedDay == date("2027-01-02T00:00:00Z"))
    #expect(model.displayedMonth == date("2027-01-01T00:00:00Z"))
    model.clear()
  }

  @Test
  func repeatedSaveWhileResponseIsDelayedPublishesOnce() async throws {
    let service = CalendarServiceStub()
    await service.setCreateDelay(true)
    let saved = event()
    await service.setEvents([saved])
    let model = CalendarModel(service: service, initialDate: saved.startAt, timeZone: .gmt)
    let draft = try CalendarEventDraft(
      title: saved.title, startAt: saved.startAt, endAt: saved.endAt,
      allDay: false, note: nil, kind: saved.kind
    )
    model.create(draft)
    await eventually { await service.createCount == 1 }
    for _ in 0..<5 { model.create(draft) }
    #expect(model.requiresNavigationProtection)
    #expect(model.pendingDraft == draft)
    #expect(model.saveRevision == 0)
    await service.releaseCreate()
    await eventually { !model.isMutating && !model.isLoading }
    #expect(await service.createCount == 1)
    #expect(model.saveRevision == 1)
    #expect(model.events == [saved])
    #expect(model.pendingDraft == nil)
    #expect(!model.requiresNavigationProtection)
  }

  @Test
  func clearedSessionCannotPublishLateMutationResponse() async throws {
    let service = CalendarServiceStub()
    await service.setCreateDelay(true)
    let model = CalendarModel(service: service, initialDate: date("2026-11-25T12:00:00Z"), timeZone: .gmt)
    let draft = try CalendarEventDraft(title: "저녁", startAt: date("2026-11-25T12:00:00Z"), endAt: date("2026-11-25T13:00:00Z"), allDay: false, note: nil, kind: .ours)
    model.create(draft)
    #expect(model.requiresNavigationProtection)
    await eventually { await service.createCount == 1 }
    model.clear()
    await service.releaseCreate()
    await eventually { await service.createCompleted }
    try? await Task.sleep(for: .milliseconds(20))
    #expect(model.events.isEmpty)
    #expect(model.pendingDraft == nil)
    #expect(model.saveRevision == 0)
    #expect(!model.requiresNavigationProtection)
    #expect(await service.lastRange == nil)
    #expect(!model.isMutating)
  }

  @Test
  func monthGridStartsOnCorrectWeekday() {
    let model = CalendarModel(service: CalendarServiceStub(), initialDate: date("2026-11-25T12:00:00Z"), timeZone: .gmt)
    #expect(model.leadingEmptyDays == 0) // November 1, 2026 is Sunday
    model.changeMonth(by: 1)
    #expect(model.leadingEmptyDays == 2) // December 1 is Tuesday
  }

  @Test
  func gridDatesMatchSelectedDayAfterMonthStartsWithSkippedMidnight() throws {
    let zone = try #require(TimeZone(identifier: "America/Asuncion"))
    let model = CalendarModel(service: CalendarServiceStub(), initialDate: date("2023-10-01T12:00:00Z"), timeZone: zone)
    #expect(model.days.count == 31)
    let secondDay = try #require(model.days.dropFirst().first)
    model.select(secondDay)
    #expect(secondDay == model.selectedDay)
    model.changeMonth(by: 1)
    #expect(model.days.first == model.selectedDay)
  }

  @Test
  func localMonthRequestsUTCOverlappingBoundaryDays() async {
    let service = CalendarServiceStub()
    let zone = TimeZone(secondsFromGMT: 9 * 3600)!
    let model = CalendarModel(service: service, initialDate: date("2026-11-25T12:00:00Z"), timeZone: zone)
    model.load()
    await eventually { await service.lastRange != nil }
    #expect(await service.lastRange == CalendarDateRange(from: "2026-10-31", to: "2026-11-30"))
  }

  @Test
  func upcomingPreviewUsesItsOwnUTCWindowAndSkipsPastEvents() async throws {
    let service = CalendarServiceStub()
    let zone = try #require(TimeZone(identifier: "Asia/Seoul"))
    let now = date("2026-11-30T18:00:00Z")  // December 1, 03:00 in Seoul.
    let model = CalendarModel(service: service, initialDate: date("2026-04-01T03:00:00Z"), timeZone: zone)
    let originalMonth = model.displayedMonth
    let next = event(start: "2026-12-02T12:00:00Z", end: "2026-12-02T13:00:00Z")
    await service.setEvents([
      event(start: "2026-12-04T12:00:00Z", end: "2026-12-04T13:00:00Z"),
      event(start: "2026-11-30T16:00:00Z", end: "2026-11-30T17:00:00Z"),
      next,
    ])
    await model.refreshUpcoming(now: now)
    #expect(await service.lastRange == CalendarDateRange(from: "2026-11-30", to: "2026-12-30"))
    #expect(model.upcoming == .event(next))
    #expect(model.displayedMonth == originalMonth)

    model.openUpcoming(next, now: now)
    #expect(model.selectedDay == date("2026-12-01T15:00:00Z"))
    model.clear()
    #expect(model.upcoming == .loading)
  }

  @Test
  func monthRangeAndOvernightEventsAppearOnBothDays() async throws {
    let service = CalendarServiceStub()
    let model = CalendarModel(service: service, initialDate: date("2026-11-25T12:00:00Z"), timeZone: .gmt)
    await service.setEvents([event(start: "2026-11-30T23:00:00Z", end: "2026-12-01T01:00:00Z")])
    model.load()
    await eventually { model.events.count == 1 }
    #expect(await service.lastRange == CalendarDateRange(from: "2026-11-01", to: "2026-11-30"))
    #expect(model.events(on: date("2026-11-30T12:00:00Z")).count == 1)
    model.select(date("2026-12-01T12:00:00Z"))
    #expect(model.events(on: model.selectedDay).count == 1)
  }

  @Test
  func allDayEditorShowsInclusiveEndAndPreservesExclusiveStoredEnd() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
    let start = date("2026-11-24T15:00:00Z")
    let exclusiveEnd = date("2026-11-26T15:00:00Z")
    let displayedEnd = CalendarEditorDates.displayedEnd(exclusiveEnd, allDay: true, calendar: calendar)
    #expect(calendar.isDate(displayedEnd, inSameDayAs: date("2026-11-25T15:00:00Z")))
    #expect(CalendarEditorDates.exclusiveEnd(displayedEnd, allDay: true, calendar: calendar) == exclusiveEnd)
    #expect(CalendarEditorDates.displayedEnd(exclusiveEnd, allDay: false, calendar: calendar) == exclusiveEnd)
  }

  @Test
  func changingTimedStartResetsEndToOneHourLater() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
    let start = date("2026-11-25T14:30:00Z") // 23:30 local
    let previousEnd = date("2026-11-26T05:00:00Z")
    #expect(CalendarEditorDates.endAfterStartChange(start, previousEnd: previousEnd, allDay: false, calendar: calendar) == date("2026-11-25T15:30:00Z"))
    #expect(CalendarEditorDates.endAfterStartChange(start, previousEnd: previousEnd, allDay: true, calendar: calendar) == previousEnd)
  }

  @Test
  func onlyAuthorCanEditMineWhileEitherCanEditOurs() {
    let mine = event(kind: .mine, authorSlot: .one)
    let ours = event(kind: .ours, authorSlot: .one)
    #expect(mine.canEdit(as: .one))
    #expect(!mine.canEdit(as: .two))
    #expect(ours.canEdit(as: .two))
  }

  @Test
  func movingAnEventAcrossMonthsRevealsTheNewDay() async throws {
    let service = CalendarServiceStub()
    let original = event()
    let moved = event(start: "2026-12-01T00:30:00Z", end: "2026-12-01T01:30:00Z")
    await service.setEvents([original])
    await service.setUpdateResponse(moved)
    let model = CalendarModel(service: service, initialDate: original.startAt, timeZone: .gmt)
    model.inspect(original.startAt)
    let draft = try CalendarEventDraft(title: moved.title, startAt: moved.startAt, endAt: moved.endAt, allDay: false, note: nil, kind: moved.kind)
    model.update(original, draft: draft, as: .one)
    await eventually { !model.isMutating && !model.isLoading }

    #expect(model.selectedDay == date("2026-12-01T00:00:00Z"))
    #expect(model.events(on: model.selectedDay) == [moved])
    #expect(model.dayPanel == .expanded)
    #expect(await service.lastRange == CalendarDateRange(from: "2026-12-01", to: "2026-12-31"))
  }

  @Test(arguments: [WoorisaiAPIError.transport, .schemaDrift, .undocumentedResponse(statusCode: 502)])
  func uncertainWriteKeepsDraftWithoutAutomaticResend(failure: WoorisaiAPIError) async throws {
    let service = CalendarServiceStub()
    await service.setFailure(failure)
    let model = CalendarModel(service: service, initialDate: date("2026-11-25T12:00:00Z"), timeZone: .gmt)
    let draft = try CalendarEventDraft(title: "저녁", startAt: date("2026-11-25T12:00:00Z"), endAt: date("2026-11-25T13:00:00Z"), allDay: false, note: nil, kind: .ours)
    model.create(draft)
    model.create(draft)
    await eventually { model.uncertainMutation }
    model.create(draft)
    #expect(model.saveRevision == 0)
    #expect(await service.createCount == 1)
    #expect(model.pendingDraft == draft)
    #expect(model.requiresNavigationProtection)
    model.abandonUncertainMutation()
    #expect(!model.uncertainMutation)
    #expect(!model.requiresNavigationProtection)
    #expect(await service.createCount == 1)
  }

  private func eventually(_ condition: @escaping () async -> Bool) async {
    for _ in 0..<100 {
      if await condition() { return }
      try? await Task.sleep(for: .milliseconds(20))
    }
    Issue.record("Timed out waiting for calendar state")
  }
}

private func date(_ value: String) -> Date {
  ISO8601DateFormatter().date(from: value)!
}

private func event(start: String = "2026-11-25T12:00:00Z", end: String = "2026-11-25T13:00:00Z", kind: CalendarEventKind = .mine, authorSlot: ParticipantSlot = .one) -> CalendarEvent {
  CalendarEvent(id: 1, title: "저녁", startAt: date(start), endAt: date(end), allDay: false, note: nil, kind: kind, author: DiaryParticipant(slot: authorSlot, displayName: "봄"), createdAt: date(start), updatedAt: date(start))
}

private actor CalendarServiceStub: CalendarServing {
  var events: [CalendarEvent] = []
  var lastRange: CalendarDateRange?
  var createCount = 0
  var failure: WoorisaiAPIError?
  var updateResponse: CalendarEvent?
  var createCompleted = false
  private var createDelay = false
  private var continuation: CheckedContinuation<Void, Never>?
  func setCreateDelay(_ value: Bool) { createDelay = value }
  func releaseCreate() { continuation?.resume(); continuation = nil }
  func setEvents(_ value: [CalendarEvent]) { events = value }
  func setFailure(_ value: WoorisaiAPIError) { failure = value }
  func setUpdateResponse(_ value: CalendarEvent) { updateResponse = value }
  func listCalendarEvents(range: CalendarDateRange) async throws -> [CalendarEvent] { lastRange = range; return events }
  func createCalendarEvent(_ draft: CalendarEventDraft) async throws -> CalendarEvent {
    createCount += 1
    if createDelay { await withCheckedContinuation { continuation = $0 } }
    createCompleted = true
    if let failure { throw failure }
    return event()
  }
  func getCalendarEvent(id: Int64) async throws -> CalendarEvent { return event() }
  func updateCalendarEvent(id: Int64, draft: CalendarEventDraft) async throws -> CalendarEvent {
    guard let updateResponse else { return event() }
    events = [updateResponse]
    return updateResponse
  }
  func deleteCalendarEvent(id: Int64) async throws {}
}
