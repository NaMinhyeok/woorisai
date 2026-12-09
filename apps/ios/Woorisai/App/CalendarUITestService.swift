#if DEBUG
  import Foundation
  import WoorisaiAPI

  // UI-test-only responses; production always uses the generated client.
  extension WoorisaiUITestService: CalendarServing {
    func listCalendarEvents(range: CalendarDateRange) async throws -> [CalendarEvent] {
      guard usesCalendarUXFixture else { return [] }
      let formatter = DateFormatter()
      formatter.locale = Locale(identifier: "en_US_POSIX")
      formatter.calendar = Calendar(identifier: .gregorian)
      formatter.timeZone = .gmt
      formatter.dateFormat = "yyyy-MM-dd"
      guard let start = formatter.date(from: range.from), let lastDay = formatter.date(from: range.to) else {
        throw WoorisaiAPIError.invalidRequest
      }
      let end = lastDay.addingTimeInterval(86_400)
      return calendarFixtures.filter { $0.startAt < end && $0.endAt > start }
    }
    func createCalendarEvent(_ draft: CalendarEventDraft) async throws -> CalendarEvent {
      guard usesCalendarUXFixture else { throw WoorisaiAPIError.invalidRequest }
      let event = CalendarEvent(
        id: nextCalendarFixtureID, title: draft.title,
        startAt: draft.startAt, endAt: draft.endAt, allDay: draft.allDay, note: draft.note,
        kind: draft.kind, author: Self.upcomingCalendarFixture.author,
        createdAt: .now, updatedAt: .now
      )
      nextCalendarFixtureID += 1
      calendarFixtures.append(event)
      if usesCalendarLostSaveResponse {
        try await Task.sleep(for: .seconds(5))
        throw WoorisaiAPIError.transport
      }
      return event
    }
    func getCalendarEvent(id: Int64) async throws -> CalendarEvent {
      guard usesCalendarUXFixture, let event = calendarFixtures.first(where: { $0.id == id }) else {
        throw WoorisaiAPIError.notFound
      }
      return event
    }
    func updateCalendarEvent(id: Int64, draft: CalendarEventDraft) async throws -> CalendarEvent {
      guard usesCalendarUXFixture, let index = calendarFixtures.firstIndex(where: { $0.id == id }) else {
        throw WoorisaiAPIError.notFound
      }
      let original = calendarFixtures[index]
      let changed = CalendarEvent(
        id: id, title: draft.title, startAt: draft.startAt, endAt: draft.endAt,
        allDay: draft.allDay, note: draft.note, kind: draft.kind, author: original.author,
        createdAt: original.createdAt, updatedAt: .now
      )
      calendarFixtures[index] = changed
      return changed
    }

    func deleteCalendarEvent(id: Int64) async throws {
      guard usesCalendarUXFixture, let index = calendarFixtures.firstIndex(where: { $0.id == id }) else {
        throw WoorisaiAPIError.notFound
      }
      calendarFixtures.remove(at: index)
    }

    static let upcomingCalendarFixture: CalendarEvent = {
      let now = Date.now
      let calendar = Calendar.current
      let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
      let start = calendar.date(bySettingHour: 18, minute: 30, second: 0, of: tomorrow) ?? tomorrow
      return CalendarEvent(
        id: 700, title: "연남동 저녁 약속", startAt: start, endAt: start.addingTimeInterval(3600),
        allDay: false, note: nil, kind: .ours,
        author: DiaryParticipant(slot: .one, displayName: "봄"), createdAt: now, updatedAt: now
      )
    }()

    static let multiDayTimedCalendarFixture: CalendarEvent = {
      let now = Date.now
      let calendar = Calendar.current
      let today = calendar.startOfDay(for: now)
      let start = calendar.date(byAdding: .day, value: -2, to: today) ?? today
      let end = calendar.date(byAdding: .day, value: 1, to: today) ?? now
      return CalendarEvent(
        id: 699, title: "시간 지정 여행", startAt: start, endAt: end,
        allDay: false, note: nil, kind: .ours,
        author: upcomingCalendarFixture.author, createdAt: now, updatedAt: now
      )
    }()
  }
#endif
