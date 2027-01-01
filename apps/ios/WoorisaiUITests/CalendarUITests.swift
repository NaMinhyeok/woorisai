import XCTest

@MainActor
final class CalendarUITests: XCTestCase {
  func testLostEventResponseCanBeCheckedWithoutResubmitting() {
    let app = launch(scenario: "calendarLostSaveResponse")
    app.tabBars.buttons["일정"].tap()
    app.buttons["calendar.create"].tap()
    let field = app.textFields["calendar.title"]
    field.tap()
    field.typeText("Lost response")
    let save = app.buttons["calendar.save"]
    save.tap()
    let check = app.buttons["calendar.inspect"]
    guard check.waitForExistence(timeout: 10) else { return XCTFail("Missing read-only inspection") }
    XCTAssertEqual(field.value as? String, "Lost response")
    XCTAssertFalse(save.isEnabled)
    XCTAssertFalse(app.buttons["닫기"].isEnabled)
    check.tap()
    XCTAssertTrue(app.staticTexts["calendar.match"].waitForExistence(timeout: 6))
    XCTAssertFalse(save.isEnabled)
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = "EventRecovery"
    shot.lifetime = .keepAlways
    add(shot)
    app.buttons["다시 보내지 않고 일정 확인"].tap()
    app.alerts.buttons["초안 닫고 확인"].tap()
    XCTAssertTrue(field.waitForNonExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["Lost response"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["calendar.event.702"].exists)
  }

  func testHomeRefreshKeepsEmptyUntilRetry() {
    checkDiaryRefresh(empty: true)
  }

  func testHomeRefreshKeepsPartnerUntilRetry() {
    checkDiaryRefresh(empty: false)
  }

  private func checkDiaryRefresh(empty: Bool) {
    let app = launch(scenario: empty ? "emptyContent" : "calendarUX", extraArguments: ["--fail-first-diary-refresh"])
    let latest = app.buttons["relationship.latestDiary"]
    let previous = empty ? app.buttons["전체 일기 보기, 최근 목록에 상대 일기가 없어요"] : latest
    guard previous.waitForExistence(timeout: 7) else { return XCTFail("Missing initial diary state") }
    let label = previous.label
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
      .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)))
    let retry = app.buttons["relationship.retryDiary"]
    guard retry.waitForExistence(timeout: 6) else { return XCTFail("Missing diary refresh failure and retry") }
    XCTAssertTrue(retry.label.contains("최신 일기를 불러오지 못했어요"))
    XCTAssertTrue(retry.label.contains("다시 시도"))
    XCTAssertEqual(previous.label, label)
    retry.tap()
    XCTAssertTrue(retry.waitForNonExistence(timeout: 5))
    XCTAssertTrue(latest.waitForExistence(timeout: 5))
    XCTAssertTrue(latest.label.contains("상대의 산책"))
  }

  func testHomeShowsPartnerAboveDistinctMemory() {
    let app = launch(scenario: "calendarUX")
    let latest = app.buttons["relationship.latestDiary"]
    guard latest.waitForExistence(timeout: 7) else { return XCTFail("Missing partner") }
    XCTAssertTrue(latest.label.contains("상대의 산책"))
    let memory = app.buttons["relationship.memory"]
    XCTAssertTrue(memory.label.contains("긴 한국어 일기"))
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = "HomeMixed"
    shot.lifetime = .keepAlways
    add(shot)
    latest.tap()
    XCTAssertTrue(app.descendants(matching: .any)["diary.detail.loaded"].waitForExistence(timeout: 5))
    app.tabBars.buttons["우리 사이"].tap()
    memory.tap()
    XCTAssertTrue(app.descendants(matching: .any)["diary.entry.edit"].waitForExistence(timeout: 5))
  }

  func testHomeCreatesEventToday() {
    let app = launch(scenario: "calendarUX")
    let shortcut = app.buttons["relationship.createEvent"]
    guard shortcut.waitForExistence(timeout: 7) else { return XCTFail("Missing event action") }
    XCTAssertGreaterThanOrEqual(shortcut.frame.height, 44)
    shortcut.tap()
    assertCreateForm(in: app)
    let field = app.textFields["calendar.title"]
    field.tap()
    field.typeText("Home event")
    app.buttons["calendar.save"].tap()
    XCTAssertTrue(app.staticTexts["Home event"].waitForExistence(timeout: 6))
  }

  func testHomeOpensUpcomingEventOnItsDay() {
    let app = launch(scenario: "calendarUX")
    let shortcut = app.buttons["relationship.upcomingEvent"]
    guard shortcut.waitForExistence(timeout: 10) else { return XCTFail("Missing upcoming event shortcut") }
    XCTAssertTrue(shortcut.label.contains("연남동 저녁 약속"))
    shortcut.tap()
    XCTAssertTrue(app.staticTexts["연남동 저녁 약속"].waitForExistence(timeout: 10))
    XCTAssertFalse(app.navigationBars.firstMatch.exists)
    let selected = app.buttons.matching(NSPredicate(format: "selected == true")).allElementsBoundByIndex
    let date = selected.first { ($0.value as? String)?.contains("일정 1개") == true }
    guard let date else { return XCTFail("Selected date should describe its event count") }
    let selectedDate = date.label
    let screenshot = XCTAttachment(screenshot: app.screenshot())
    screenshot.name = "일정 첫 화면"
    screenshot.lifetime = .keepAlways
    add(screenshot)

    app.buttons["calendar.create"].tap()
    let input = app.textFields["calendar.title"]
    XCTAssertTrue(input.waitForExistence(timeout: 5))
    input.tap()
    input.typeText("E2E same day")
    app.buttons["calendar.save"].tap()
    XCTAssertTrue(app.staticTexts["E2E same day"].waitForExistence(timeout: 10))
    let sameDate = app.buttons.matching(NSPredicate(format: "selected == true AND label == %@", selectedDate)).firstMatch
    XCTAssertTrue((sameDate.value as? String)?.contains("일정 2개") == true)
    app.buttons["calendar.event.700"].tap()
    XCTAssertTrue(app.descendants(matching: .any)["calendar.event.detail"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["calendar.event.edit"].exists)
    app.navigationBars.buttons.firstMatch.tap()
    XCTAssertTrue(app.buttons["calendar.day.disclosure"].waitForExistence(timeout: 5))
    XCTAssertTrue(sameDate.isSelected)
    app.buttons["calendar.event.700"].tap()
    app.tabBars.buttons["우리 사이"].tap()
    XCTAssertTrue(shortcut.waitForExistence(timeout: 5))
    shortcut.tap()
    XCTAssertTrue(app.buttons["calendar.day.disclosure"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["calendar.event.edit"].exists)
  }

  func testExpandingOneEventLeavesTheLastWeekVisible() {
    let app = launch(scenario: "calendarUX")
    let shortcut = app.buttons["relationship.upcomingEvent"]
    guard shortcut.waitForExistence(timeout: 10) else { return XCTFail("Missing upcoming event") }
    shortcut.tap()
    let disclosure = app.buttons["calendar.day.disclosure"]
    guard disclosure.waitForExistence(timeout: 5) else { return XCTFail("Missing selected day panel") }
    let dates = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "calendar.day.cell.")).allElementsBoundByIndex
    guard let lastDate = dates.last else { return XCTFail("Missing last week") }
    disclosure.tap()
    XCTAssertEqual(disclosure.value as? String, "펼쳐짐")
    XCTAssertTrue(app.buttons["calendar.event.700"].isHittable)
    XCTAssertLessThanOrEqual(lastDate.frame.maxY, disclosure.frame.minY, "The single-row panel covers the last week")
    XCTAssertTrue(lastDate.isHittable)
  }

  func testContinuingTimedEventShowsItsActualStartDate() throws {
    let app = openCalendar(scenario: "calendarMultiDayTimed")
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: .now)
    let start = try XCTUnwrap(calendar.date(byAdding: .day, value: -2, to: today))
    let cell = app.buttons["calendar.day.cell.\(today.timeIntervalSinceReferenceDate)"]
    XCTAssertTrue(cell.waitForExistence(timeout: 5))
    cell.tap()
    let event = app.buttons["calendar.event.699"]
    guard event.waitForExistence(timeout: 5) else { return XCTFail("Missing continuing timed event") }
    capture(app, name: "계속되는 시간 지정 일정")
    XCTAssertTrue(event.label.contains(start.formatted(.dateTime.month().day())), event.label)
    event.tap()
    XCTAssertTrue(app.navigationBars["시간 지정 여행"].waitForExistence(timeout: 5))
    app.navigationBars.buttons.firstMatch.tap()
    XCTAssertTrue(cell.isSelected)
  }

  func testCalendarKeepsOnePanelAcrossDateTapsAndDrag() {
    let app = openCalendar()
    let disclosure = app.buttons["calendar.day.disclosure"]
    XCTAssertFalse(disclosure.exists)
    let dates = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "calendar.day.cell.")).allElementsBoundByIndex
    guard dates.count >= 3 else { return XCTFail("Expected selectable dates") }
    for date in dates.prefix(3) {
      let key = date.identifier
      app.buttons[key].tap()
      XCTAssertTrue(disclosure.exists)
      XCTAssertTrue(app.buttons[key].isSelected)
      XCTAssertTrue(app.tabBars.buttons["일기"].isHittable)
    }
    XCTAssertEqual(disclosure.value as? String, "접힘")
    let origin = disclosure.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
    origin.press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: 0, dy: -120)))
    XCTAssertEqual(disclosure.value as? String, "펼쳐짐")
    disclosure.tap()
    XCTAssertEqual(disclosure.value as? String, "접힘")
  }

  func testCalendarTabOpensMonthAndCreateForm() {
    let app = openCalendar()
    app.buttons["calendar.create"].tap()
    assertCreateForm(in: app)
  }

  func testAccessibilityCalendarKeepsTheMonthGridCompactAndDatesSelectable() {
    let app = launch(scenario: "calendarUX", extraArguments: [
      "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
    ])
    let tab = app.tabBars.buttons["일정"]
    XCTAssertTrue(tab.waitForExistence(timeout: 10))
    tab.tap()
    let dates = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "calendar.day.cell."))
    let first = dates.firstMatch
    guard first.waitForExistence(timeout: 5) else { return XCTFail("Expected accessible dates") }
    capture(app, name: "접근성 큰 글자 월간 그리드")
    XCTAssertLessThanOrEqual(first.frame.height, 81, "Tall cells push the last week under navigation")
    XCTAssertGreaterThanOrEqual(first.frame.height, 44)
    let dateWithEvent = dates.allElementsBoundByIndex.first { ($0.value as? String)?.contains("일정 1개") == true }
    guard let dateWithEvent else { return XCTFail("The grid must announce the number of events") }
    dateWithEvent.tap()
    XCTAssertTrue(app.buttons["calendar.event.700"].waitForExistence(timeout: 5))
  }

  func testBlankTitleShowsSpecificCorrectionAndCanBeSavedAfterTyping() {
    let app = openCalendar(scenario: "calendarUX")
    app.buttons["calendar.create"].tap()
    let save = app.buttons["calendar.save"]
    XCTAssertTrue(save.waitForExistence(timeout: 5))
    save.tap()
    let hint = app.staticTexts["일정 제목을 입력해 주세요."]
    guard hint.waitForExistence(timeout: 5) else { return XCTFail("Missing specific title correction") }
    XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
    capture(app, name: "제목 누락과 입력 위치")
    app.textFields["calendar.title"].typeText("Corrected picnic")
    XCTAssertTrue(hint.waitForNonExistence(timeout: 5))
    save.tap()
    XCTAssertTrue(app.buttons["calendar.event.701"].waitForExistence(timeout: 5))
  }

  func testCalendarSwipesBetweenMonthsAndReturnsToToday() {
    let app = openCalendar()
    let month = app.staticTexts["calendar.month"]
    let initialMonth = month.label
    let y = month.frame.maxY + 94 - app.frame.minY
    let origin = app.coordinate(withNormalizedOffset: .zero)
    let left = origin.withOffset(CGVector(dx: app.frame.width * 0.16, dy: y))
    let right = origin.withOffset(CGVector(dx: app.frame.width * 0.84, dy: y))

    right.press(forDuration: 0.05, thenDragTo: left)
    XCTAssertNotEqual(month.label, initialMonth)
    left.press(forDuration: 0.05, thenDragTo: right)
    XCTAssertEqual(month.label, initialMonth)

    right.press(forDuration: 0.05, thenDragTo: left)
    XCTAssertNotEqual(month.label, initialMonth)
    let today = app.buttons["calendar.today"]
    guard today.exists else { return XCTFail("Missing return-to-today control") }
    today.tap()
    XCTAssertEqual(month.label, initialMonth)
  }

  func testEmptyDayCardOpensCreateForm() {
    let app = openCalendar()
    let date = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "calendar.day.cell.")).firstMatch
    date.tap()
    let add = app.buttons["calendar.empty.add"]
    guard add.waitForExistence(timeout: 5) else { return XCTFail("Empty day is not actionable") }
    add.tap()
    assertCreateForm(in: app)
  }

  func testClosingEditedCalendarFormCanKeepOrDiscardDraft() {
    let app = openCalendar()
    app.buttons["calendar.create"].tap()
    let title = app.textFields["calendar.title"]
    guard title.waitForExistence(timeout: 5) else { return XCTFail("Missing event title") }
    title.tap()
    title.typeText("Unfinished picnic")
    let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.073))
    top.press(forDuration: 0.05, thenDragTo: top.withOffset(CGVector(dx: 0, dy: 370)))
    XCTAssertEqual(title.value as? String, "Unfinished picnic")
    app.buttons["닫기"].tap()

    let keepEditing = app.buttons["계속 작성"]
    guard keepEditing.waitForExistence(timeout: 5) else {
      return XCTFail("Closing an edited event discarded the draft without asking")
    }
    capture(app, name: "일정 초안 닫기 확인")
    keepEditing.tap()
    XCTAssertEqual(title.value as? String, "Unfinished picnic")
    app.buttons["닫기"].tap()
    app.buttons["변경사항 버리기"].tap()
    XCTAssertTrue(app.staticTexts["calendar.month"].waitForExistence(timeout: 5))
    XCTAssertFalse(title.exists)
  }

  func testCalendarDeleteOffersExplicitCancelAndRemovesOnlyAfterConfirmation() {
    let app = launch(scenario: "calendarUX")
    app.buttons["relationship.upcomingEvent"].tap()
    let event = app.buttons["calendar.event.700"]
    guard event.waitForExistence(timeout: 5) else { return XCTFail("Missing upcoming event") }
    event.tap()
    let delete = app.buttons["일정 삭제"]
    guard delete.waitForExistence(timeout: 5) else { return XCTFail("Missing delete action") }
    delete.tap()

    let cancel = app.buttons["취소"]
    guard cancel.waitForExistence(timeout: 5) else {
      return XCTFail("Calendar delete confirmation has no explicit cancel action")
    }
    capture(app, name: "일정 삭제와 취소")
    cancel.tap()
    XCTAssertTrue(delete.isHittable)
    delete.tap()
    app.buttons["삭제"].tap()
    XCTAssertTrue(app.buttons["calendar.empty.add"].waitForExistence(timeout: 5))
    XCTAssertFalse(event.exists)
  }

  func testLargeCalendarEditorShowsSaveProgressAndRecoveryWithoutScrolling() {
    let app = launch(scenario: "calendarLostSaveResponse", extraArguments: [
      "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
    ])
    app.tabBars.buttons["일정"].tap()
    app.buttons["calendar.create"].tap()
    saveEvent(named: "Accessible picnic", in: app)
    let progress = app.staticTexts["일정을 저장하는 중이에요"]
    if progress.waitForExistence(timeout: 3) {
      XCTAssertTrue(app.frame.contains(progress.frame), "Saving must be visible without scrolling")
    } else {
      XCTFail("Saving must be visible without scrolling")
    }
    XCTAssertFalse(app.buttons["calendar.save"].isEnabled)
    let check = app.buttons["다시 보내지 않고 일정 확인"]
    guard check.waitForExistence(timeout: 10) else { return XCTFail("Missing recovery action") }
    XCTAssertTrue(check.isHittable, "The only available recovery action must be visible")
    capture(app, name: "큰 글자 일정 저장 결과 복구")
    check.tap()
    app.alerts.buttons["초안 닫고 확인"].tap()
    XCTAssertTrue(app.buttons["calendar.event.701"].waitForExistence(timeout: 5))
  }

  func testLostSaveResponseLetsUserCheckCalendarWithoutResending() {
    let app = openCalendar(scenario: "calendarLostSaveResponse")
    app.buttons["다음 달"].tap()
    let dates = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "calendar.day.cell.")).allElementsBoundByIndex
    guard dates.count > 14 else { return XCTFail("Missing next month dates") }
    let day = app.buttons[dates[14].identifier]
    day.tap()
    app.buttons["calendar.empty.add"].tap()
    saveEvent(named: "Lost response picnic", in: app)
    let save = app.buttons["calendar.save"]
    XCTAssertFalse(save.isEnabled)
    XCTAssertFalse(app.buttons["닫기"].isEnabled)
    XCTAssertTrue(app.staticTexts["일정을 저장하는 중이에요"].exists)
    let check = app.buttons["다시 보내지 않고 일정 확인"]
    guard check.waitForExistence(timeout: 10) else { return XCTFail("No way to check the calendar without resending") }
    XCTAssertEqual(app.textFields["calendar.title"].value as? String, "Lost response picnic")
    XCTAssertFalse(save.isEnabled)
    check.tap()
    app.alerts.buttons["초안 유지"].tap()
    XCTAssertTrue(check.exists)
    XCTAssertFalse(save.isEnabled)
    check.tap()
    app.alerts.buttons["초안 닫고 확인"].tap()
    XCTAssertTrue(save.waitForNonExistence(timeout: 5))
    XCTAssertTrue(app.buttons["calendar.event.701"].waitForExistence(timeout: 5))
    XCTAssertTrue(day.isSelected)
    XCTAssertEqual(day.value as? String, "일정 1개")
  }

  func testCreatingTwoEventsInNextMonthKeepsThemOnTheSelectedDay() {
    let app = openCalendar(scenario: "calendarUX")
    let month = app.staticTexts["calendar.month"]
    let originalMonth = month.label
    app.buttons["다음 달"].tap()
    XCTAssertNotEqual(month.label, originalMonth)
    // The only seeded event is always tomorrow, so a date late in the next month is empty.
    let dates = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "calendar.day.cell.")).allElementsBoundByIndex
    guard dates.count > 14 else { return XCTFail("Missing days in next month") }
    let selectedDate = app.buttons[dates[14].identifier]
    selectedDate.tap()
    let add = app.buttons["calendar.empty.add"]
    guard add.waitForExistence(timeout: 5) else { return XCTFail("Expected empty date") }
    add.tap()
    saveEvent(named: "Morning coffee", in: app)
    XCTAssertTrue(app.buttons["calendar.event.701"].waitForExistence(timeout: 5))
    app.buttons["calendar.create"].tap()
    saveEvent(named: "Evening walk", in: app)
    XCTAssertTrue(app.buttons["calendar.event.702"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["calendar.event.701"].isHittable)
    XCTAssertTrue(selectedDate.isSelected)
    XCTAssertEqual(selectedDate.value as? String, "일정 2개")
  }

  private func saveEvent(named name: String, in app: XCUIApplication) {
    let input = app.textFields["calendar.title"]
    guard input.waitForExistence(timeout: 5) else { return XCTFail("Missing the event editor") }
    input.tap()
    input.typeText(name)
    app.buttons["calendar.save"].tap()
  }

  func testSingleDayAllDayEventCanBeSavedAsTimed() {
    let app = openCalendar(scenario: "calendarUX")
    app.buttons["calendar.create"].tap()
    let allDay = app.switches["종일"]
    guard allDay.waitForExistence(timeout: 5) else { return XCTFail("Missing all-day switch") }
    let switchControl = allDay.coordinate(withNormalizedOffset: CGVector(dx: 0.91, dy: 0.5))
    switchControl.tap()
    XCTAssertEqual(allDay.value as? String, "1")
    saveEvent(named: "One day event", in: app)
    let event = app.buttons["calendar.event.701"]
    guard event.waitForExistence(timeout: 5) else { return XCTFail("All-day event was not saved") }
    XCTAssertTrue(event.label.contains("종일"))
    event.tap()
    app.buttons["calendar.event.edit"].tap()
    XCTAssertTrue(allDay.waitForExistence(timeout: 5))
    switchControl.tap()
    XCTAssertEqual(allDay.value as? String, "0")
    let save = app.buttons["calendar.save"]
    save.tap()
    guard save.waitForNonExistence(timeout: 5) else {
      return XCTFail("Converting a single-day all-day event produced invalid equal times")
    }
    app.navigationBars.buttons.firstMatch.tap()
    XCTAssertTrue(event.waitForExistence(timeout: 5))
    XCTAssertFalse(event.label.contains("종일"))
  }

  private func capture(_ app: XCUIApplication, name: String) {
    let screenshot = XCTAttachment(screenshot: app.screenshot())
    screenshot.name = name
    screenshot.lifetime = .keepAlways
    add(screenshot)
  }

  private func openCalendar(scenario: String = "success") -> XCUIApplication {
    let app = launch(scenario: scenario)
    let tab = app.tabBars.buttons["일정"]
    XCTAssertTrue(tab.waitForExistence(timeout: 10))
    tab.tap()
    XCTAssertTrue(app.staticTexts["calendar.month"].waitForExistence(timeout: 10))
    return app
  }

  private func launch(scenario: String, extraArguments: [String] = []) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments += ["--login-options-ui-test-scenario", scenario] + extraArguments
    app.launch()
    let participant = app.descendants(matching: .any)["loginOptions.participant.1"]
    XCTAssertTrue(participant.waitForExistence(timeout: 10))
    participant.tap()
    let pin = app.descendants(matching: .any)["authentication.pin"]
    XCTAssertTrue(pin.waitForExistence(timeout: 10))
    pin.tap()
    pin.typeText("0123")
    return app
  }

  private func assertCreateForm(in app: XCUIApplication) {
    XCTAssertTrue(app.textFields["calendar.title"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["calendar.save"].exists)
  }
}
