import UIKit
import XCTest

@MainActor
final class WoorisaiLaunchTests: XCTestCase {
  private static let scenarioArgument = "--login-options-ui-test-scenario"
  private static let header = "우리 둘만의 작은 마음 기록"
  private static let loadingMessage = "두 사람의 이름을 불러오고 있어요."
  private static let unavailableMessage =
    "지금은 로그인할 사람을 확인할 수 없어요. 잠시 후 다시 시도해 주세요."
  private static let failureMessage =
    "로그인 정보를 불러오지 못했어요. 네트워크 연결을 확인하고 다시 시도해 주세요."
  private static let longFirstName =
    "가나다라마바사아자차카타파하가나다라마바사아자차카타파하"
  private static let longSecondName = "우리사이에서사용하는아주긴두번째참가자이름"
  private static let accessibilityExtraExtraExtraLarge =
    "accessibility-extra-extra-extra-large"
  private static let relationshipMediaFixtures = [
    MediaFixture(
      id: "10000000-0000-0000-0000-000000000001",
      fileName: "portrait-heart.jpg",
      expectedViewerAspectRatio: 360 / 640
    ),
    MediaFixture(
      id: "10000000-0000-0000-0000-000000000002",
      fileName: "landscape-picnic.jpg",
      expectedViewerAspectRatio: 640 / 360
    ),
    MediaFixture(
      id: "10000000-0000-0000-0000-000000000003",
      fileName: "panorama-sunset.jpg",
      expectedViewerAspectRatio: 960 / 240
    ),
    MediaFixture(
      id: "10000000-0000-0000-0000-000000000004",
      fileName: "square-cookie.jpg",
      expectedViewerAspectRatio: 1
    ),
  ]
  private static let diaryMediaFixtures = [
    MediaFixture(
      id: "20000000-0000-0000-0000-000000000001",
      fileName: "portrait-flower.jpg",
      expectedViewerAspectRatio: 360 / 640
    ),
    MediaFixture(
      id: "20000000-0000-0000-0000-000000000002",
      fileName: "landscape-table.jpg",
      expectedViewerAspectRatio: 640 / 360
    ),
    MediaFixture(
      id: "20000000-0000-0000-0000-000000000003",
      fileName: "panorama-river.jpg",
      expectedViewerAspectRatio: 960 / 240
    ),
    MediaFixture(
      id: "20000000-0000-0000-0000-000000000004",
      fileName: "square-dessert.jpg",
      expectedViewerAspectRatio: 1
    ),
  ]

  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  func testLoginShowsOriginalCompanions() {
    let app = launch(scenario: "success")

    let companions = element("woorisai.companions", in: app)
    XCTAssertTrue(companions.waitForExistence(timeout: 5))
    XCTAssertEqual(companions.label, "우리사이의 두 친구, 몽이와 새미")
  }

  func testSuccessShowsBothParticipantNames() {
    let app = launch(scenario: "success")

    XCTAssertTrue(element("loginOptions.loaded", in: app).waitForExistence(timeout: 5))
    XCTAssertTrue(element("loginOptions.participant.1", in: app).exists)
    XCTAssertTrue(element("loginOptions.participant.2", in: app).exists)
    XCTAssertTrue(app.staticTexts["봄"].exists)
    XCTAssertTrue(app.staticTexts["여름"].exists)
  }

  func testSuccessFollowsSystemAppearance() {
    let expectedColorScheme: String
    switch XCUIDevice.shared.appearance {
    case .light:
      expectedColorScheme = "light"
    case .dark:
      expectedColorScheme = "dark"
    case .unspecified:
      XCTFail("The test device must report a concrete system appearance")
      return
    @unknown default:
      XCTFail("The test device reported an unsupported system appearance")
      return
    }

    let app = launch(scenario: "success")

    XCTAssertTrue(element("loginOptions.loaded", in: app).waitForExistence(timeout: 5))
    let colorScheme = element("loginOptions.colorScheme", in: app)
    XCTAssertTrue(colorScheme.exists)
    XCTAssertEqual(colorScheme.label, expectedColorScheme)
  }

  func testRelationshipReasonKeyboardDismissesOnBackgroundTap() {
    let app = launch(scenario: "relationship")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    openRelationshipScoreComposer(in: app)

    let reason = element("relationship.reason", in: app)
    XCTAssertTrue(reason.waitForExistence(timeout: 5))
    scrollToHittable(reason, in: app)
    reason.tap()

    dismissKeyboard(in: app)
    XCTAssertTrue(reason.exists)
  }

  func testDiaryEditorKeyboardDismissesOnBackgroundTap() {
    let app = launch(scenario: "emptyContent")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    openDiaryTab(in: app)
    XCTAssertTrue(element("diary.loaded", in: app).waitForExistence(timeout: 5))

    let openComposer = element("diary.empty.create", in: app)
    XCTAssertTrue(openComposer.exists)
    openComposer.tap()

    let content = element("diary.entry.content", in: app)
    XCTAssertTrue(content.waitForExistence(timeout: 5))
    content.tap()

    dismissKeyboard(in: app)
    XCTAssertTrue(content.exists)
  }

  func testSuccessSupportsAccessibilityExtraExtraExtraLargeText() {
    let app = launch(scenario: "longNames")

    XCTAssertTrue(element("loginOptions.loaded", in: app).waitForExistence(timeout: 5))
    let dynamicTypeMarker = element("loginOptions.dynamicTypeSize", in: app)
    XCTAssertTrue(dynamicTypeMarker.exists)
    XCTAssertEqual(dynamicTypeMarker.label, Self.accessibilityExtraExtraExtraLarge)
    XCTAssertTrue(element("loginOptions.participant.1", in: app).exists)
    XCTAssertTrue(element("loginOptions.participant.2", in: app).exists)
    let firstName = app.staticTexts[Self.longFirstName]
    let secondName = app.staticTexts[Self.longSecondName]
    XCTAssertTrue(firstName.exists)
    XCTAssertTrue(secondName.exists)
    XCTAssertGreaterThan(firstName.frame.height, 80)
    let secondNameYBeforeScroll = secondName.frame.minY

    XCTAssertTrue(app.scrollViews.firstMatch.exists)
    app.swipeUp()
    XCTAssertLessThan(secondName.frame.minY, secondNameYBeforeScroll)
  }

  func testUnavailableCanRetryToSuccess() {
    let app = launch(scenario: "unavailableThenSuccess")

    XCTAssertTrue(element("loginOptions.unavailable", in: app).waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts[Self.unavailableMessage].exists)

    let retry = element("loginOptions.retry", in: app)
    XCTAssertTrue(retry.exists)
    retry.tap()

    XCTAssertTrue(element("loginOptions.loaded", in: app).waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["봄"].exists)
    XCTAssertTrue(app.staticTexts["여름"].exists)
  }

  func testLoadingStateIsDeterministic() {
    let app = launch(scenario: "loading")

    XCTAssertTrue(element("loginOptions.loading", in: app).waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts[Self.loadingMessage].exists)
  }

  func testGeneralFailureCanRetryToSuccess() {
    let app = launch(scenario: "failureThenSuccess")

    XCTAssertTrue(element("loginOptions.failed", in: app).waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts[Self.failureMessage].exists)

    let retry = element("loginOptions.retry", in: app)
    XCTAssertTrue(retry.exists)
    retry.tap()

    XCTAssertTrue(element("loginOptions.loaded", in: app).waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["봄"].exists)
    XCTAssertTrue(app.staticTexts["여름"].exists)
  }

  func testRejectedPINCanBeEnteredAgainThenShowsRelationship() {
    let app = launch(scenario: "authenticationRejectedThenSuccess")

    enterPIN("9999", participantSlot: 1, in: app)
    XCTAssertTrue(element("authentication.rejected", in: app).waitForExistence(timeout: 5))

    submitPIN("0123", in: app)

    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))
    XCTAssertTrue(element("relationship.outgoingScore", in: app).waitForExistence(timeout: 5))
  }

  func testSessionCredentialRejectionReturnsToPINRecovery() {
    let app = launch(scenario: "sessionCredentialRejected")
    enterPIN("0123", participantSlot: 1, in: app)

    let rejected = element("authentication.rejected", in: app)
    XCTAssertTrue(rejected.waitForExistence(timeout: 10))
    XCTAssertTrue(element("authentication.pinEntry", in: app).exists)
    XCTAssertTrue(element("authentication.actionBar", in: app).exists)
    // A rejected PIN keeps the keyboard up so the user can retype without re-tapping the field.
    XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))

    submitPIN("0123", in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 10))
  }

  /// The number pad has no return key, so the background tap is its only dismissal. An incomplete
  /// PIN must survive it: dismissing is not submitting, and auto-submit must not fire below 4 digits.
  func testNumberPadCanBeDismissedWithoutSubmitting() {
    let app = launch(scenario: "success")
    let participant = element("loginOptions.participant.1", in: app)
    XCTAssertTrue(participant.waitForExistence(timeout: 5))
    participant.tap()

    let pin = element("authentication.pin", in: app)
    XCTAssertTrue(pin.waitForExistence(timeout: 5))
    scrollToHittable(pin, in: app, maximumSwipes: 3)
    pin.tap()
    pin.typeText("012")

    let keyboard = app.keyboards.firstMatch
    XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
    tapWarmBackground(in: app)

    let keyboardDismissed = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "exists == false"),
      object: keyboard
    )
    XCTAssertEqual(XCTWaiter.wait(for: [keyboardDismissed], timeout: 5), .completed)
    XCTAssertTrue(element("authentication.pinEntry", in: app).exists)
    XCTAssertFalse(element("relationship.loaded", in: app).exists)
  }

  /// Tapping a control while the keyboard is up must reach that control, not be eaten by the
  /// background dismissal. The conversation composer relies on this: 전송 keeps focus for the next
  /// reply, so a background tap layer in front of the content would silently break consecutive sends.
  func testBackgroundKeyboardDismissalDoesNotSwallowComposerTaps() {
    let app = launch(scenario: "diaryCRUD")
    enterPIN("0123", participantSlot: 1, in: app)
    openDiaryTab(in: app)
    openDiaryDetail(entryID: 501, in: app)

    let input = element("diary.comment.input", in: app)
    XCTAssertTrue(input.waitForExistence(timeout: 10))
    scrollToHittable(input, in: app, maximumSwipes: 20)
    input.tap()
    input.typeText("배경 탭 회귀 확인")
    XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))

    let send = element("diary.comment.create", in: app)
    XCTAssertTrue(waitForEnabled(send))
    send.tap()

    // The send landed and the keyboard stayed up for the next reply.
    XCTAssertTrue(element("diary.comment.903", in: app).waitForExistence(timeout: 10))
    XCTAssertTrue(app.keyboards.firstMatch.exists)
  }

  func testAccessibilityPINActionsStackVertically() {
    let app = launch(scenario: "longNames")
    let participant = element("loginOptions.participant.1", in: app)
    XCTAssertTrue(participant.waitForExistence(timeout: 5))
    scrollToHittable(participant, in: app)
    participant.tap()

    let pin = element("authentication.pin", in: app)
    XCTAssertTrue(pin.waitForExistence(timeout: 10))
    scrollToHittable(pin, in: app)
    pin.tap()
    pin.typeText("012")

    dismissKeyboard(in: app)

    let cancel = element("authentication.cancel", in: app)
    let submit = element("authentication.submit", in: app)
    XCTAssertTrue(cancel.waitForExistence(timeout: 5))
    XCTAssertTrue(submit.waitForExistence(timeout: 5))
    scrollToHittable(submit, in: app)
    XCTAssertEqual(cancel.frame.midX, submit.frame.midX, accuracy: 1)
    XCTAssertGreaterThan(submit.frame.minY, cancel.frame.maxY)
  }

  func testSettingsSessionActionsOfferExplicitCancel() {
    let app = launch(scenario: "relationship")
    enterPIN("0123", participantSlot: 1, in: app)
    app.tabBars.buttons["설정"].tap()
    let lock = element("settings.lock", in: app)
    scrollToHittable(lock, in: app)
    lock.tap()
    let keepUsing = app.alerts.buttons["계속 사용하기"]
    guard keepUsing.waitForExistence(timeout: 5) else { return XCTFail("App lock needs an explicit cancel") }
    keepUsing.tap()

    let forget = element("settings.forget", in: app)
    scrollToHittable(forget, in: app)
    forget.tap()
    let cancel = app.alerts.buttons["취소"]
    guard cancel.waitForExistence(timeout: 5) else { return XCTFail("Forgetting login needs an explicit cancel") }
    cancel.tap()
    XCTAssertTrue(element("settings.currentParticipant", in: app).exists)
  }

  func testAuthenticatedRelationshipShowsScoresHistoryThreadAndLocksFromSettings() {
    let app = launch(scenario: "relationship")
    enterPIN("0123", participantSlot: 1, in: app)

    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))
    XCTAssertTrue(element("relationship.hero", in: app).exists)
    XCTAssertTrue(element("relationship.scores", in: app).exists)
    XCTAssertFalse(element("relationship.signOut", in: app).exists)

    let outgoingScore = element("relationship.outgoingScore", in: app)
    let incomingScore = element("relationship.incomingScore", in: app)
    XCTAssertEqual(outgoingScore.value as? String, "70점")
    XCTAssertEqual(incomingScore.value as? String, "82점")

    openRelationshipScoreComposer(in: app)
    let preview = element("relationship.scorePreview", in: app)
    XCTAssertTrue(preview.waitForExistence(timeout: 5))
    XCTAssertEqual(preview.value as? String, "현재 70점, 목표 70점, 변화 없음")
    closeCleanSheet(in: app)

    let history = element("relationship.history.101", in: app)
    scrollToHittable(history, in: app)
    XCTAssertTrue(history.exists)
    history.tap()
    XCTAssertTrue(element("relationship.thread.loaded", in: app).waitForExistence(timeout: 5))
    XCTAssertTrue(element("relationship.thread.origin", in: app).exists)
    XCTAssertTrue(element("relationship.thread.comment.301", in: app).exists)
    XCTAssertTrue(app.staticTexts["여름"].exists)
    XCTAssertTrue(app.staticTexts["나도 고마워"].exists)

    let commentInput = element("relationship.thread.commentInput", in: app)
    XCTAssertTrue(commentInput.waitForExistence(timeout: 5))
    commentInput.tap()
    commentInput.typeText("E2E relationship reply")
    dismissKeyboard(in: app)
    let createComment = element("relationship.thread.createComment", in: app)
    XCTAssertTrue(waitForEnabled(createComment))
    createComment.tap()
    XCTAssertTrue(
      element("relationship.thread.comment.302", in: app).waitForExistence(timeout: 10)
    )

    app.navigationBars.buttons.element(boundBy: 0).tap()
    lockSessionFromSettings(in: app)

    XCTAssertTrue(element("loginOptions.loaded", in: app).waitForExistence(timeout: 5))
    XCTAssertFalse(element("relationship.loaded", in: app).exists)
  }

  func testManyHistoryKeepsDashboardCompactAndOpensArchive() {
    let app = launch(scenario: "manyHistory")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    for id in 101...103 {
      let history = element("relationship.history.\(id)", in: app)
      scrollToVisible(history, in: app, maximumSwipes: 20)
      XCTAssertTrue(history.exists)
    }
    XCTAssertFalse(element("relationship.history.104", in: app).exists)

    let openArchive = element("relationship.history.openArchive", in: app)
    scrollToHittable(openArchive, in: app, maximumSwipes: 20)
    openArchive.tap()
    XCTAssertTrue(element("relationship.history.archive", in: app).waitForExistence(timeout: 5))

    for id in 101...104 {
      let archivedHistory = element("relationship.history.\(id)", in: app)
      scrollToVisible(archivedHistory, in: app, maximumSwipes: 20)
      XCTAssertTrue(archivedHistory.exists)
    }
    XCTAssertFalse(element("relationship.history.nextPage", in: app).exists)

    // Regression: pushing a thread FROM the archive used to collide with the archive's own
    // stack slot (navigationDestination(isPresented:) vs the bound path) — the push was
    // swallowed or popped the archive. The whole card is now the tap target.
    let archivedEntry = element("relationship.history.101", in: app)
    scrollToHittable(archivedEntry, in: app, maximumSwipes: 20)
    archivedEntry.tap()
    XCTAssertTrue(element("relationship.thread.loaded", in: app).waitForExistence(timeout: 5))

    // Popping the thread must land back on the archive, not on the dashboard.
    app.navigationBars.buttons.element(boundBy: 0).tap()
    XCTAssertTrue(element("relationship.history.archive", in: app).waitForExistence(timeout: 5))
  }

  func testHistoryArchiveShowsPagingProgressFailureAndRetry() {
    let app = launch(scenario: "pagedHistoryFailure")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    let openArchive = element("relationship.history.openArchive", in: app)
    scrollToHittable(openArchive, in: app, maximumSwipes: 20)
    openArchive.tap()
    XCTAssertTrue(element("relationship.history.archive", in: app).waitForExistence(timeout: 5))

    let nextPage = element("relationship.history.nextPage", in: app)
    scrollToHittable(nextPage, in: app, maximumSwipes: 20)
    nextPage.tap()
    XCTAssertTrue(app.staticTexts["이전 기록 불러오는 중"].waitForExistence(timeout: 2))
    XCTAssertTrue(element("relationship.history.notice", in: app).waitForExistence(timeout: 10))

    let retry = element("relationship.history.retry", in: app)
    scrollToHittable(retry, in: app, maximumSwipes: 20)
    XCTAssertTrue(waitForEnabled(retry, timeout: 5))
    retry.tap()
    let lastHistory = element("relationship.history.104", in: app)
    scrollToVisible(lastHistory, in: app, maximumSwipes: 20)
    XCTAssertFalse(element("relationship.history.notice", in: app).exists)
    XCTAssertFalse(element("relationship.history.nextPage", in: app).exists)
  }

  func testBackgroundHidesAuthenticatedAccessibilityAndRestoresAfterActivation() {
    let app = launch(scenario: "relationship")
    enterPIN("0123", participantSlot: 1, in: app)
    let relationship = element("relationship.loaded", in: app)
    XCTAssertTrue(relationship.waitForExistence(timeout: 5))

    XCUIDevice.shared.press(.home)
    XCTAssertTrue(app.wait(for: .runningBackground, timeout: 5))
    XCTAssertFalse(relationship.exists)

    app.activate()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
    XCTAssertTrue(relationship.waitForExistence(timeout: 5))
  }

  func testConflictDoesNotRetryAndOffersExplicitReload() {
    let app = launch(scenario: "relationshipConflict")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    openRelationshipScoreComposer(in: app)

    let increment = element("relationship.targetScore.increment", in: app)
    XCTAssertTrue(increment.waitForExistence(timeout: 5))
    scrollToHittable(increment, in: app)
    increment.tap()

    let preview = element("relationship.scorePreview", in: app)
    XCTAssertEqual(preview.value as? String, "현재 70점, 목표 71점, 1점 올라감")

    let create = element("relationship.createScoreChange", in: app)
    XCTAssertTrue(create.isEnabled)
    scrollToHittable(create, in: app)
    create.tap()

    let conflict = app.alerts.firstMatch
    XCTAssertTrue(conflict.waitForExistence(timeout: 5))
    let reload = conflict.buttons.firstMatch
    XCTAssertTrue(reload.waitForExistence(timeout: 5))
    XCTAssertTrue(waitForHittable(reload, timeout: 5))
    reload.tap()
    XCTAssertTrue(conflict.waitForNonExistence(timeout: 5))
    XCTAssertTrue(element("relationship.composer", in: app).exists)
  }

  func testUnknownScoreOutcomeBuffersPushUntilExplicitResolution() {
    let app = launch(scenario: "relationshipUnknownOutcomeWithPush")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    openRelationshipScoreComposer(in: app)
    let increment = element("relationship.targetScore.increment", in: app)
    XCTAssertTrue(increment.waitForExistence(timeout: 5))
    increment.tap()

    let submit = element("relationship.createScoreChange", in: app)
    XCTAssertTrue(waitForEnabled(submit))
    submit.tap()

    let recovery = element("relationship.mutation.openRecovery", in: app)
    XCTAssertTrue(recovery.waitForExistence(timeout: 10))
    XCTAssertTrue(element("relationship.composer", in: app).exists)
    XCTAssertFalse(element("relationship.thread.loaded", in: app).exists)
    XCTAssertFalse(submit.isEnabled)
    XCTAssertEqual(
      element("relationship.scorePreview", in: app).value as? String,
      "현재 70점, 목표 71점, 1점 올라감"
    )

    recovery.tap()
    let reload = element("relationship.mutation.reloadLatest", in: app)
    XCTAssertTrue(reload.waitForExistence(timeout: 5))
    reload.tap()

    XCTAssertTrue(recovery.waitForExistence(timeout: 10))
    XCTAssertTrue(waitForEnabled(recovery, timeout: 10))
    recovery.tap()
    let resolveSaved = element("relationship.mutation.resolveSaved", in: app)
    XCTAssertFalse(resolveSaved.exists && resolveSaved.isEnabled)
    let confirmRetry = element("relationship.mutation.confirmRetry", in: app)
    XCTAssertTrue(confirmRetry.waitForExistence(timeout: 5))
    XCTAssertTrue(waitForEnabled(confirmRetry, timeout: 10))
    confirmRetry.tap()

    XCTAssertTrue(element("relationship.composer", in: app).exists)
    XCTAssertFalse(element("relationship.thread.loaded", in: app).exists)
    XCTAssertTrue(waitForEnabled(submit, timeout: 5))
    submit.tap()

    XCTAssertTrue(element("relationship.composer", in: app).waitForNonExistence(timeout: 10))
    XCTAssertTrue(element("relationship.thread.loaded", in: app).waitForExistence(timeout: 10))
    XCTAssertTrue(element("relationship.thread.comment.301", in: app).exists)
  }

  func testUnknownRelationshipCommentOutcomeKeepsPushBufferedUntilRetrySucceeds() {
    let app = launch(scenario: "relationshipCommentUnknownOutcomeWithPush")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    let history = element("relationship.history.101", in: app)
    scrollToHittable(history, in: app, maximumSwipes: 20)
    history.tap()
    XCTAssertTrue(element("relationship.thread.loaded", in: app).waitForExistence(timeout: 5))

    let commentInput = element("relationship.thread.commentInput", in: app)
    XCTAssertTrue(commentInput.waitForExistence(timeout: 5))
    commentInput.tap()
    commentInput.typeText("E2E relationship comment unknown draft")
    dismissKeyboard(in: app)

    let submit = element("relationship.thread.createComment", in: app)
    XCTAssertTrue(waitForEnabled(submit))
    submit.tap()

    let recovery = element("relationship.commentMutation.openRecovery", in: app)
    XCTAssertTrue(recovery.waitForExistence(timeout: 10))
    XCTAssertFalse(element("relationship.thread.notFound", in: app).exists)

    recovery.tap()
    let reloadLatest = element("relationship.commentMutation.reloadLatest", in: app)
    XCTAssertTrue(reloadLatest.waitForExistence(timeout: 5))
    reloadLatest.tap()

    let notCommittedMessage = app.staticTexts[
      "제출 전 댓글이 모두 그대로이고 같은 새 댓글은 없어요. 직접 다시 시도할 수 있어요."
    ]
    XCTAssertTrue(notCommittedMessage.waitForExistence(timeout: 10))
    XCTAssertTrue(waitForEnabled(recovery, timeout: 10))
    recovery.tap()

    let resolveSaved = element("relationship.commentMutation.resolveSaved", in: app)
    XCTAssertFalse(resolveSaved.exists && resolveSaved.isEnabled)
    let confirmRetry = element("relationship.commentMutation.confirmRetry", in: app)
    XCTAssertTrue(confirmRetry.waitForExistence(timeout: 5))
    XCTAssertTrue(waitForEnabled(confirmRetry, timeout: 10))
    confirmRetry.tap()

    XCTAssertTrue(commentInput.waitForExistence(timeout: 5))
    XCTAssertTrue(
      (commentInput.value as? String)?.contains("E2E relationship comment unknown draft") == true
    )
    XCTAssertFalse(
      element("relationship.thread.notFound", in: app).waitForExistence(timeout: 2)
    )

    XCTAssertTrue(waitForEnabled(submit, timeout: 10))
    submit.tap()

    XCTAssertTrue(element("relationship.thread.notFound", in: app).waitForExistence(timeout: 10))
  }

  func testAuthenticatedDiaryTabShowsWarmPrivateJournalFailureState() {
    let app = launch(scenario: "relationship")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    let diaryTab = app.tabBars.buttons["일기"]
    XCTAssertTrue(diaryTab.exists)
    diaryTab.tap()

    XCTAssertTrue(element("diary.screen", in: app).waitForExistence(timeout: 5))
    XCTAssertTrue(element("diary.failed", in: app).waitForExistence(timeout: 5))
    XCTAssertTrue(element("diary.retry", in: app).exists)
    XCTAssertTrue(element("diary.createEntry.open", in: app).exists)
    XCTAssertFalse(element("diary.signOut", in: app).exists)
  }

  func testThreadAttachmentExitCanContinueOrDiscardOnlyPhoto() {
    let app = XCUIApplication()
    app.launchArguments = [Self.scenarioArgument, "relationship", "--ui-test-thread-attachment"]
    app.launch()
    enterPIN("0123", participantSlot: 1, in: app)
    let history = element("relationship.history.101", in: app)
    XCTAssertTrue(history.waitForExistence(timeout: 5))
    history.tap()
    let back = element("relationship.thread.requestBack", in: app)
    guard back.waitForExistence(timeout: 5) else { return XCTFail("Missing attachment-protected back action") }
    let comment = element("relationship.thread.commentInput", in: app)
    comment.tap()
    comment.typeText("Draft text")
    back.tap()
    let keep = app.alerts.buttons["계속 작성하기"]
    guard keep.waitForExistence(timeout: 5) else { return XCTFail("Missing explicit action to keep the attachment draft") }
    keep.tap()
    XCTAssertTrue(back.exists)
    XCTAssertEqual(comment.value as? String, "Draft text")
    back.tap()
    app.alerts.buttons["첨부 지우고 나가기"].tap()
    XCTAssertTrue(comment.waitForNonExistence(timeout: 5))
    history.tap()
    XCTAssertTrue(comment.waitForExistence(timeout: 5))
    XCTAssertEqual(comment.value as? String, "Draft text")
    XCTAssertFalse(back.exists)
  }

  func testScoreDraftCanBeKeptOrDiscardedExplicitly() {
    let app = launch(scenario: "relationship")
    enterPIN("0123", participantSlot: 1, in: app)
    openRelationshipScoreComposer(in: app)
    let reason = element("relationship.reason", in: app)
    scrollToHittable(reason, in: app)
    reason.tap()
    reason.typeText("Synthetic score draft")
    let cancel = app.buttons["취소"]
    cancel.tap()
    let keep = app.alerts.buttons["계속 작성하기"]
    guard keep.waitForExistence(timeout: 5) else { return XCTFail("Draft confirmation needs an explicit keep action") }
    let screenshot = XCTAttachment(screenshot: app.screenshot())
    screenshot.name = "마음 초안 계속 작성 또는 폐기"
    screenshot.lifetime = .keepAlways
    add(screenshot)
    keep.tap()
    XCTAssertEqual(reason.value as? String, "Synthetic score draft")
    cancel.tap()
    app.alerts.buttons["초안 지우기"].tap()
    XCTAssertTrue(reason.waitForNonExistence(timeout: 5))
  }

  func testLongScoreReasonRemainsExpandedWhenKeyboardAppears() {
    let app = launch(scenario: "longScoreReason")
    enterPIN("0123", participantSlot: 1, in: app)

    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))
    let historyReason = element("relationship.history.reason.701", in: app)
    scrollToVisible(historyReason, in: app, maximumSwipes: 20)
    let historyReasonHeight = historyReason.frame.height

    let history = element("relationship.history.701", in: app)
    scrollToHittable(history, in: app, maximumSwipes: 20)
    history.tap()

    XCTAssertTrue(element("relationship.thread.loaded", in: app).waitForExistence(timeout: 5))
    let detailReason = element("relationship.thread.reason.701", in: app)
    XCTAssertTrue(detailReason.waitForExistence(timeout: 5))
    XCTAssertTrue(detailReason.label.contains("여섯 번째 줄까지 키보드가 떠도 보여야 해요."))
    XCTAssertGreaterThan(detailReason.frame.height, historyReasonHeight + 1)
    let expandedReasonHeight = detailReason.frame.height

    let commentInput = element("relationship.thread.commentInput", in: app)
    scrollToHittable(commentInput, in: app, maximumSwipes: 20)
    commentInput.tap()
    XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))

    XCTAssertGreaterThan(detailReason.frame.height, historyReasonHeight + 1)
    XCTAssertEqual(detailReason.frame.height, expandedReasonHeight, accuracy: 1)
  }

  func testAuthenticatedAdaptiveContentRemainsNavigableAtAccessibilityTextSize() {
    executionTimeAllowance = 600
    let app = launch(scenario: "adaptiveContent")
    enterPIN("0123", participantSlot: 1, in: app)

    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))
    openRelationshipScoreComposer(in: app)
    let preview = element("relationship.scorePreview", in: app)
    scrollToVisible(preview, in: app, maximumSwipes: 20)
    assertContainedHorizontally(preview, in: app)
    closeCleanSheet(in: app)

    let history = element("relationship.history.401", in: app)
    scrollToHittable(history, in: app, maximumSwipes: 20)
    history.tap()
    XCTAssertTrue(element("relationship.thread.loaded", in: app).waitForExistence(timeout: 5))
    let longReason = app.staticTexts.matching(
      NSPredicate(
        format: "label CONTAINS %@",
        "작은 화면과 큰 글자에서도 전체 내용을 천천히 읽을 수 있어야 해요."
      )
    ).firstMatch
    XCTAssertTrue(longReason.waitForExistence(timeout: 5))
    scrollToVisible(longReason, in: app, maximumSwipes: 20, direction: .down)
    assertContainedHorizontally(longReason, in: app)

    let relationshipComment = element("relationship.thread.comment.402", in: app)
    scrollToVisible(relationshipComment, in: app, maximumSwipes: 20)
    assertContainedHorizontally(relationshipComment, in: app)
    let relationshipCommentText = app.staticTexts.matching(
      NSPredicate(
        format: "label CONTAINS %@",
        "자연스럽게 여러 줄로 보여야 해요."
      )
    ).firstMatch
    XCTAssertTrue(relationshipCommentText.waitForExistence(timeout: 5))

    app.navigationBars.buttons.element(boundBy: 0).tap()
    openDiaryTab(in: app)

    XCTAssertTrue(element("diary.loaded", in: app).waitForExistence(timeout: 5))
    let entry = element("diary.entry.501", in: app)
    scrollToVisible(entry, in: app, maximumSwipes: 20)
    assertContainedHorizontally(entry, in: app)
    let conversation = element("diary.entry.501.open", in: app)
    scrollToHittable(conversation, in: app, maximumSwipes: 20)
    conversation.tap()

    XCTAssertTrue(element("diary.detail.loaded", in: app).waitForExistence(timeout: 5))
    let diaryContent = app.staticTexts.matching(
      NSPredicate(
        format: "label CONTAINS %@",
        "상세 화면에서 끝까지 읽을 수 있어야 합니다."
      )
    ).firstMatch
    scrollToVisible(diaryContent, in: app, maximumSwipes: 20, direction: .down)
    assertContainedHorizontally(diaryContent, in: app)
    let partnerComment = element("diary.comment.601", in: app)
    scrollToVisible(partnerComment, in: app, maximumSwipes: 20)
    assertContainedHorizontally(partnerComment, in: app)
    let partnerCommentText = app.staticTexts.matching(
      NSPredicate(format: "label CONTAINS %@", "본문이 서로 겹치지 않아야 해요.")
    ).firstMatch
    XCTAssertTrue(partnerCommentText.waitForExistence(timeout: 5))
    let ownComment = element("diary.comment.602", in: app)
    scrollToVisible(ownComment, in: app, maximumSwipes: 20)
    assertContainedHorizontally(ownComment, in: app)
    let ownCommentText = app.staticTexts.matching(
      NSPredicate(format: "label CONTAINS %@", "관리 버튼을 누를 수 있어야 해요.")
    ).firstMatch
    XCTAssertTrue(ownCommentText.waitForExistence(timeout: 5))

    let commentInput = element("diary.comment.input", in: app)
    XCTAssertTrue(commentInput.waitForExistence(timeout: 5))
    assertContainedHorizontally(commentInput, in: app)
    let createComment = element("diary.comment.create", in: app)
    XCTAssertTrue(createComment.exists)
    assertContainedHorizontally(createComment, in: app)
    commentInput.tap()
    dismissKeyboard(in: app)
  }

  func testDiaryWithoutCommentsKeepsTheEmptyConversationVisibleOnOpen() {
    let app = launch(scenario: "diaryWithoutComments")
    enterPIN("0123", participantSlot: 1, in: app)
    openDiaryTab(in: app)
    openDiaryDetail(entryID: 701, in: app)

    let diaryContent = app.staticTexts.matching(
      NSPredicate(format: "label CONTAINS %@", "댓글이 없을 때는 일기 본문부터")
    ).firstMatch
    XCTAssertTrue(diaryContent.waitForExistence(timeout: 5))
    XCTAssertTrue(
      diaryContent.isHittable,
      "댓글이 없는 일기는 상세 진입 직후 일기 본문부터 보여야 합니다."
    )
  }

  func testDiaryWithCommentsShowsTheLatestCommentOnOpen() {
    let app = launch(scenario: "diaryCRUD")
    enterPIN("0123", participantSlot: 1, in: app)
    openDiaryTab(in: app)
    openDiaryDetail(entryID: 501, in: app)

    let latestComment = element("diary.comment.602", in: app)
    XCTAssertTrue(latestComment.waitForExistence(timeout: 5))
    XCTAssertTrue(
      latestComment.isHittable,
      "댓글이 있는 일기는 상세 진입 직후 최신 댓글이 보여야 합니다."
    )
  }

  func testSlotTwoReversesDirectionalScoresAndDiaryOwnership() {
    let app = launch(scenario: "adaptiveContent")
    enterPIN("0123", participantSlot: 2, in: app)

    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))
    XCTAssertEqual(element("relationship.outgoingScore", in: app).value as? String, "82점")
    XCTAssertEqual(element("relationship.incomingScore", in: app).value as? String, "70점")

    XCTAssertFalse(element("relationship.memory", in: app).exists)
    let large = XCTAttachment(screenshot: app.screenshot())
    large.name = "HomeLarge"
    large.lifetime = .keepAlways
    add(large)

    var previous = element("relationship.incomingScore", in: app)
    for id in ["relationship.createDiary", "relationship.editScore.open", "relationship.createEvent"] {
      let action = element(id, in: app)
      XCTAssertLessThanOrEqual(previous.frame.maxY, action.frame.minY)
      scrollToHittable(action, in: app)
      XCTAssertTrue(action.isHittable)
      XCTAssertGreaterThanOrEqual(action.frame.height, 44)
      assertContainedHorizontally(action, in: app)
      previous = action
    }

    openDiaryTab(in: app)
    XCTAssertTrue(element("diary.loaded", in: app).waitForExistence(timeout: 5))
    openDiaryDetail(entryID: 501, in: app)

    scrollToTop(in: app)
    XCTAssertFalse(element("diary.entry.edit", in: app).exists)
    XCTAssertFalse(element("diary.entry.delete", in: app).exists)

    let ownCommentMenu = element("diary.comment.601.menu", in: app)
    scrollToHittable(ownCommentMenu, in: app, maximumSwipes: 20)
    XCTAssertTrue(ownCommentMenu.exists)
    XCTAssertFalse(element("diary.comment.602.menu", in: app).exists)
  }

  func testMediaRichShowsPreloadedUploadAndAdaptiveGalleriesWithViewerRoundTrips() {
    executionTimeAllowance = 300
    let app = launch(scenario: "mediaRich")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    openRelationshipScoreComposer(in: app)
    let preloadedUpload = app.descendants(matching: .any).matching(
      NSPredicate(format: "identifier BEGINSWITH %@", "media.upload.")
    ).firstMatch
    XCTAssertTrue(preloadedUpload.waitForExistence(timeout: 10))
    scrollToVisible(preloadedUpload, in: app, maximumSwipes: 20)
    XCTAssertTrue(
      app.staticTexts["portrait-selected.jpg"].waitForExistence(timeout: 10)
    )

    let increment = element("relationship.targetScore.increment", in: app)
    scrollToHittable(
      increment,
      in: app,
      maximumSwipes: 20,
      direction: .down
    )
    increment.tap()
    let submitScore = element("relationship.createScoreChange", in: app)
    XCTAssertTrue(waitForEnabled(submitScore, timeout: 10))
    submitScore.tap()
    XCTAssertTrue(element("relationship.composer", in: app).waitForNonExistence(timeout: 10))

    // The whole card is now the navigation link; its center can land on an inner media tile
    // button, which wins the tap. Tap the (non-interactive) reason text to navigate.
    let mediaHistory = element("relationship.history.reason.801", in: app)
    scrollToHittable(mediaHistory, in: app, maximumSwipes: 20)
    mediaHistory.tap()
    XCTAssertTrue(element("relationship.thread.loaded", in: app).waitForExistence(timeout: 5))
    let relationshipComment = element("relationship.thread.comment.802", in: app)
    scrollToVisible(relationshipComment, in: app, maximumSwipes: 20)
    assertSquareMediaTilesAndViewerRoundTrips(
      Self.relationshipMediaFixtures,
      within: relationshipComment,
      in: app
    )
    assertViewerPagesAcrossTheWholeGroup(
      Self.relationshipMediaFixtures,
      within: relationshipComment,
      in: app
    )
    let relationshipVideoComment = element("relationship.thread.comment.803", in: app)
    scrollToVisible(relationshipVideoComment, in: app, maximumSwipes: 20)
    assertVideoViewerRoundTrips(
      attachmentID: "10000000-0000-0000-0000-000000000005",
      fileName: "tiny-memory.mp4",
      within: relationshipVideoComment,
      in: app
    )

    app.navigationBars.buttons.element(boundBy: 0).tap()
    openDiaryTab(in: app)
    XCTAssertTrue(element("diary.loaded", in: app).waitForExistence(timeout: 5))
    openDiaryDetail(entryID: 551, in: app)
    assertSquareMediaTilesAndViewerRoundTrips(
      Self.diaryMediaFixtures,
      within: app,
      in: app
    )
    assertViewerPagesAcrossTheWholeGroup(
      Self.diaryMediaFixtures,
      within: app,
      in: app
    )
  }

  func testMixedAttachmentGroupKeepsEveryKindAndPagesAcrossThem() {
    let app = launch(scenario: "mediaMixedGroup")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    // The whole card is now the navigation link; its center can land on an inner media tile
    // button, which wins the tap. Tap the (non-interactive) reason text to navigate.
    let mediaHistory = element("relationship.history.reason.801", in: app)
    scrollToHittable(mediaHistory, in: app, maximumSwipes: 20)
    mediaHistory.tap()
    XCTAssertTrue(element("relationship.thread.loaded", in: app).waitForExistence(timeout: 5))

    let mixedComment = element("relationship.thread.comment.804", in: app)
    scrollToVisible(mixedComment, in: app, maximumSwipes: 20)
    assertMixedGroupKeepsEveryAttachmentAndPagesAcrossKinds(
      within: mixedComment,
      in: app
    )
  }

  func testCorruptVideoCanBeDiscardedDownloadedAgainAndPlayed() {
    let app = launch(scenario: "mediaCorruptVideoThenRecovery")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    // The whole card is now the navigation link; its center can land on an inner media tile
    // button, which wins the tap. Tap the (non-interactive) reason text to navigate.
    let mediaHistory = element("relationship.history.reason.801", in: app)
    scrollToHittable(mediaHistory, in: app, maximumSwipes: 20)
    mediaHistory.tap()
    XCTAssertTrue(element("relationship.thread.loaded", in: app).waitForExistence(timeout: 5))

    let videoComment = element("relationship.thread.comment.803", in: app)
    scrollToVisible(videoComment, in: app, maximumSwipes: 20)
    let preview = videoComment.descendants(matching: .button).matching(
      NSPredicate(format: "label CONTAINS %@", "tiny-memory.mp4")
    ).firstMatch
    XCTAssertTrue(preview.waitForExistence(timeout: 10))
    scrollToHittable(preview, in: app, maximumSwipes: 20)
    preview.tap()

    let viewer = element("media.videoViewer", in: app)
    XCTAssertTrue(viewer.waitForExistence(timeout: 10))
    let failure = element("media.videoViewer.failure", in: app)
    if !failure.waitForExistence(timeout: 2) {
      let playPause = element("media.videoViewer.playPause", in: app)
      XCTAssertTrue(playPause.waitForExistence(timeout: 5))
      playPause.tap()
    }
    XCTAssertTrue(failure.waitForExistence(timeout: 10))
    XCTAssertTrue(element("media.viewer.close", in: app).exists)

    let retry = element("media.videoViewer.retry", in: app)
    XCTAssertTrue(retry.waitForExistence(timeout: 5))
    retry.tap()

    let recoveredPlayPause = element("media.videoViewer.playPause", in: app)
    XCTAssertTrue(recoveredPlayPause.waitForExistence(timeout: 10))
    let progress = element("media.videoViewer.progress", in: app)
    XCTAssertTrue(progress.waitForExistence(timeout: 5))
    XCTAssertEqual(progress.label, "동영상 재생 진행")
    XCTAssertTrue(waitForSemanticPlaybackDurationReady(progress, timeout: 5))
    let initialValue = semanticPlaybackValue(of: progress)
    XCTAssertNotNil(initialValue)

    recoveredPlayPause.tap()
    XCTAssertTrue(waitForLabel(recoveredPlayPause, equalTo: "동영상 일시 정지"))
    XCTAssertTrue(
      waitForSemanticPlaybackValueChange(
        progress,
        from: initialValue ?? "",
        timeout: 5
      )
    )

    let close = element("media.viewer.close", in: app)
    XCTAssertTrue(close.waitForExistence(timeout: 5))
    close.tap()
    XCTAssertTrue(viewer.waitForNonExistence(timeout: 5))
  }

  func testHomePrioritizesBothScoresAndWritingBeforeUpdates() {
    let app = launch(scenario: "diaryCRUD")
    enterPIN("0123", participantSlot: 2, in: app)
    let latest = element("relationship.latestDiary", in: app)
    XCTAssertTrue(latest.waitForExistence(timeout: 10))
    let write = element("relationship.createDiary", in: app)
    let heart = element("relationship.editScore.open", in: app)
    let event = element("relationship.createEvent", in: app)
    for score in ["relationship.outgoingScore", "relationship.incomingScore"] {
      XCTAssertLessThanOrEqual(element(score, in: app).frame.maxY, write.frame.minY)
    }
    for button in [write, heart, event] {
      XCTAssertGreaterThanOrEqual(button.frame.height, 44)
    }
    XCTAssertTrue(write.isHittable && heart.isHittable)
    XCTAssertLessThanOrEqual(write.frame.maxY, latest.frame.minY)
    XCTAssertLessThanOrEqual(heart.frame.maxY, latest.frame.minY)
    XCTAssertLessThanOrEqual(latest.frame.maxY, event.frame.minY)
  }

  func testDiaryWriteRenderedContrastInSystemAppearance() throws {
    let app = launch(scenario: "diaryCRUD")
    let scheme = element("loginOptions.colorScheme", in: app).label
    XCTAssertEqual(scheme, XCUIDevice.shared.appearance == .dark ? "dark" : "light")
    enterPIN("0123", participantSlot: 2, in: app)
    XCTAssertTrue(element("relationship.latestDiary", in: app).waitForExistence(timeout: 10))
    let write = element("relationship.createDiary", in: app)
    XCTAssertTrue(write.isHittable)
    XCTAssertGreaterThanOrEqual(write.frame.height, 44)
    let capture = write.screenshot()
    let evidence = XCTAttachment(screenshot: capture)
    evidence.name = "DiaryWrite-\(scheme)"
    evidence.lifetime = .keepAlways
    add(evidence)
    let ratio = try diaryWriteContrast(capture.image)
    print("DiaryWrite-\(scheme) contrast: \(ratio)")
    XCTAssertGreaterThanOrEqual(ratio, 4.5)
  }

  private func diaryWriteContrast(_ image: UIImage) throws -> Double {
    let source = try XCTUnwrap(image.cgImage)
    // 중앙 글자 영역만 사용해 둥근 모서리와 왼쪽 아이콘을 제외한다.
    let bounds = CGRect(x: 0, y: 0, width: source.width, height: source.height)
    let text = try XCTUnwrap(source.cropping(to: bounds.insetBy(
      dx: bounds.width * 0.3, dy: bounds.height * 0.3
    )))
    let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
    let context = try XCTUnwrap(CGContext(
      data: nil, width: text.width, height: text.height, bitsPerComponent: 8,
      bytesPerRow: text.width * 4, space: space,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    ))
    context.draw(text, in: CGRect(x: 0, y: 0, width: text.width, height: text.height))
    let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
    func linear(_ byte: UInt8) -> Double {
      let value = Double(byte) / 255
      return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
    var luminance = [Double]()
    for i in stride(from: 0, to: text.width * text.height * 4, by: 4) {
      luminance.append(0.2126 * linear(pixels[i]) + 0.7152 * linear(pixels[i + 1])
        + 0.0722 * linear(pixels[i + 2]))
    }
    // 면의 중앙값과 흰 글자 내부의 상위 1% 경계로 단일 픽셀 노이즈를 피한다.
    luminance.sort()
    return (luminance[luminance.count * 99 / 100] + 0.05) / (luminance[luminance.count / 2] + 0.05)
  }

  func testHomeOpensLatestDiaryDirectly() {
    let app = launch(scenario: "diaryCRUD")
    enterPIN("0123", participantSlot: 2, in: app)
    let latest = element("relationship.latestDiary", in: app)
    guard latest.waitForExistence(timeout: 10) else { return XCTFail("Missing latest diary shortcut") }
    XCTAssertTrue(latest.isHittable)
    XCTAssertFalse(app.navigationBars.firstMatch.exists)
    let screenshot = XCTAttachment(screenshot: app.screenshot())
    screenshot.name = "우리 사이 첫 화면"
    screenshot.lifetime = .keepAlways
    add(screenshot)
    latest.tap()
    XCTAssertTrue(element("diary.detail.loaded", in: app).waitForExistence(timeout: 10))
    XCTAssertTrue(app.navigationBars.firstMatch.exists)
    app.navigationBars.buttons.firstMatch.tap()
    XCTAssertTrue(element("diary.loaded", in: app).waitForExistence(timeout: 5))
    XCTAssertFalse(app.navigationBars.firstMatch.exists)
    let entry = element("diary.entry.501.open", in: app)
    XCTAssertTrue(entry.exists)
    XCTAssertTrue(entry.label.contains("2023년"), entry.label)
    XCTAssertTrue(entry.label.contains("댓글 2"), entry.label)
    XCTAssertFalse(element("diary.entry.501.conversation", in: app).exists)
    let diaryScreenshot = XCTAttachment(screenshot: app.screenshot())
    diaryScreenshot.name = "일기 첫 화면"
    diaryScreenshot.lifetime = .keepAlways
    add(diaryScreenshot)
  }

  func testEmptyDiaryCreatesFirstEntry() {
    let app = launch(scenario: "emptyContent")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    openDiaryTab(in: app)
    XCTAssertTrue(element("diary.loaded", in: app).waitForExistence(timeout: 5))
    let emptyCreate = element("diary.empty.create", in: app)
    XCTAssertTrue(emptyCreate.waitForExistence(timeout: 5))
    XCTAssertEqual(emptyCreate.label, "첫 일기 쓰기")
    emptyCreate.tap()

    let content = element("diary.entry.content", in: app)
    XCTAssertTrue(content.waitForExistence(timeout: 5))
    content.tap()
    content.typeText("E2E first diary entry")
    dismissKeyboard(in: app)

    let submit = element("diary.entry.submit", in: app)
    XCTAssertTrue(waitForEnabled(submit))
    submit.tap()
    XCTAssertTrue(element("diary.entry.901", in: app).waitForExistence(timeout: 10))
    XCTAssertFalse(element("diary.empty", in: app).exists)
  }

  func testRelationshipComposerGroupsActionsAndWorksWithKeyboard() {
    let app = launch(scenario: "relationship")
    enterPIN("0123", participantSlot: 1, in: app)
    let history = element("relationship.history.101", in: app)
    XCTAssertTrue(history.waitForExistence(timeout: 5))
    history.tap()
    let input = element("relationship.thread.commentInput", in: app)
    let send = element("relationship.thread.createComment", in: app)
    let attachment = element("relationship.thread.media.attach", in: app)
    let tabs = app.tabBars.firstMatch
    XCTAssertTrue(input.waitForExistence(timeout: 5))
    XCTAssertTrue(tabs.buttons["일기"].isHittable)
    XCTAssertGreaterThanOrEqual(app.frame.maxX - send.frame.maxX, 24)
    XCTAssertLessThan(attachment.frame.midX, input.frame.midX)
    XCTAssertLessThan(input.frame.midX, send.frame.midX)
    input.tap()
    input.typeText("Bottom bar reply")
    XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
    XCTAssertLessThanOrEqual(send.frame.maxY, app.keyboards.firstMatch.frame.minY)
    XCTAssertTrue(send.isHittable)
    keepComposerScreenshot(app, name: "점수 대화 키보드")
    send.tap()
    XCTAssertTrue(app.staticTexts["Bottom bar reply"].waitForExistence(timeout: 8))
  }

  func testDiaryAttachmentMetadataCanScrollAboveSubmitBar() {
    let app = launch(scenario: "mediaRich")
    enterPIN("0123", participantSlot: 1, in: app)
    openDiaryTab(in: app)
    element("diary.createEntry.open", in: app).tap()
    let content = element("diary.entry.content", in: app)
    XCTAssertTrue(content.waitForExistence(timeout: 5))
    content.tap()
    content.typeText("Synthetic diary")
    XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
    XCTAssertTrue(element("diary.entry.submit", in: app).isHittable)
    keepComposerScreenshot(app, name: "일기 편집 키보드")
    dismissKeyboard(in: app)
    app.swipeUp()
    let name = app.staticTexts["landscape-selected.jpg"]
    let status = app.staticTexts["첨부 준비 완료"]
    let submit = element("diary.entry.submit", in: app)
    XCTAssertTrue(name.waitForExistence(timeout: 5))
    XCTAssertTrue(status.exists)
    XCTAssertLessThan(status.frame.maxY, submit.frame.minY)
    XCTAssertTrue(name.isHittable)
    XCTAssertTrue(submit.isHittable)
  }

  func testLargeDiaryEditorKeepsDraftHelpOutOfTheFixedFooter() {
    let app = launch(scenario: "adaptiveContent")
    enterPIN("0123", participantSlot: 1, in: app)
    openDiaryTab(in: app)
    let create = element("diary.createEntry.open", in: app)
    scrollToHittable(create, in: app)
    create.tap()
    let content = element("diary.entry.content", in: app)
    scrollToHittable(content, in: app)
    content.tap()
    content.typeText("Draft")
    dismissKeyboard(in: app)
    let note = app.staticTexts["이 기기에서 로그인한 동안 초안을 기억해요."]
    let submit = element("diary.entry.submit", in: app)
    guard note.waitForExistence(timeout: 5) else { return XCTFail("Missing draft preservation help") }
    let footer = element("diary.entry.footer", in: app)
    XCTAssertTrue(footer.exists)
    XCTAssertFalse(footer.staticTexts["이 기기에서 로그인한 동안 초안을 기억해요."].exists)
    XCTAssertTrue(submit.isHittable)
  }

  private func keepComposerScreenshot(_ app: XCUIApplication, name: String) {
    let screenshot = XCTAttachment(screenshot: app.screenshot())
    screenshot.name = name
    screenshot.lifetime = .keepAlways
    add(screenshot)
  }

  func testDiaryExitWithAttachmentOffersContinueKeepAndDiscard() {
    let app = launch(scenario: "mediaRich")
    enterPIN("0123", participantSlot: 1, in: app)
    openDiaryTab(in: app)
    let create = element("diary.createEntry.open", in: app)
    create.tap()
    let content = element("diary.entry.content", in: app)
    guard content.waitForExistence(timeout: 5) else { return XCTFail("Missing diary editor") }
    content.tap()
    content.typeText("Synthetic draft")
    let photo = app.staticTexts["landscape-selected.jpg"]
    XCTAssertTrue(photo.exists)
    let cancel = app.buttons["취소"]
    cancel.tap()
    let keepEditing = app.alerts.buttons["계속 작성하기"]
    guard keepEditing.waitForExistence(timeout: 5) else { return XCTFail("Missing explicit continue option") }
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = "첨부 일기 초안 종료 선택"
    shot.lifetime = .keepAlways
    add(shot)
    keepEditing.tap()
    XCTAssertEqual(content.value as? String, "Synthetic draft")
    XCTAssertTrue(photo.exists)

    cancel.tap()
    app.alerts.buttons["초안으로 두고 닫기"].tap()
    XCTAssertTrue(content.waitForNonExistence(timeout: 5))
    create.tap()
    XCTAssertTrue(content.waitForExistence(timeout: 5))
    XCTAssertEqual(content.value as? String, "Synthetic draft")
    XCTAssertTrue(photo.exists)

    cancel.tap()
    app.alerts.buttons["내용 버리기"].tap()
    XCTAssertTrue(content.waitForNonExistence(timeout: 5))
    create.tap()
    XCTAssertTrue(content.waitForExistence(timeout: 5))
    XCTAssertNotEqual(content.value as? String, "Synthetic draft")
    XCTAssertFalse(photo.exists)
  }

  func testDiaryCommentEditOffersContinueAndDiscardWithoutChangingOriginal() {
    let app = launch(scenario: "diaryCRUD")
    enterPIN("0123", participantSlot: 1, in: app)
    openDiaryTab(in: app)
    openDiaryDetail(entryID: 501, in: app)
    let menu = element("diary.comment.602.menu", in: app)
    scrollToHittable(menu, in: app, maximumSwipes: 20)
    menu.tap()
    app.buttons["수정"].tap()
    let input = element("diary.comment.edit.input", in: app)
    guard input.waitForExistence(timeout: 5) else { return XCTFail("Missing comment editor") }
    let original = input.value as? String
    XCTAssertNotNil(original)
    input.typeText(" draft change")
    app.buttons["취소"].tap()
    let keep = app.alerts.buttons["계속 수정하기"]
    guard keep.waitForExistence(timeout: 5) else { return XCTFail("Missing explicit continue action") }
    keepComposerScreenshot(app, name: "일기 댓글 수정 유지 또는 버리기")
    keep.tap()
    XCTAssertTrue((input.value as? String)?.contains("draft change") == true)
    app.buttons["취소"].tap()
    app.alerts.buttons["수정 내용 버리기"].tap()
    XCTAssertTrue(input.waitForNonExistence(timeout: 5))
    menu.tap()
    app.buttons["수정"].tap()
    XCTAssertTrue(input.waitForExistence(timeout: 5))
    XCTAssertEqual(input.value as? String, original)
  }

  func testDiaryDeletionAlertsOfferExplicitCancel() {
    let app = launch(scenario: "diaryCRUD")
    enterPIN("0123", participantSlot: 1, in: app)
    openDiaryTab(in: app)
    openDiaryDetail(entryID: 501, in: app)

    let commentMenu = element("diary.comment.602.menu", in: app)
    scrollToHittable(commentMenu, in: app, maximumSwipes: 20)
    commentMenu.tap()
    app.buttons["삭제"].tap()
    let cancel = app.alerts.buttons["취소"]
    guard cancel.waitForExistence(timeout: 5) else { return XCTFail("Comment deletion needs an explicit cancel") }
    cancel.tap()
    XCTAssertTrue(commentMenu.exists)

    scrollToTop(in: app)
    let entryDelete = element("diary.entry.delete", in: app)
    scrollToHittable(entryDelete, in: app, maximumSwipes: 20, direction: .down)
    entryDelete.tap()
    guard cancel.waitForExistence(timeout: 5) else { return XCTFail("Entry deletion needs an explicit cancel") }
    cancel.tap()
    XCTAssertTrue(element("diary.detail.loaded", in: app).exists)
  }

  func testDiaryCRUDUpdatesEntryCreatesEditsDeletesCommentAndDeletesEntry() {
    executionTimeAllowance = 300
    let app = launch(scenario: "diaryCRUD")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    openDiaryTab(in: app)
    XCTAssertTrue(element("diary.loaded", in: app).waitForExistence(timeout: 5))
    openDiaryDetail(entryID: 501, in: app)

    let editEntry = element("diary.entry.edit", in: app)
    scrollToHittable(editEntry, in: app, maximumSwipes: 20, direction: .down)
    editEntry.tap()
    let entryContent = element("diary.entry.content", in: app)
    XCTAssertTrue(entryContent.waitForExistence(timeout: 5))
    entryContent.tap()
    entryContent.typeText(" E2E edited")
    dismissKeyboard(in: app)
    let submitEntry = element("diary.entry.submit", in: app)
    XCTAssertTrue(waitForEnabled(submitEntry))
    submitEntry.tap()
    XCTAssertTrue(entryContent.waitForNonExistence(timeout: 10))

    let commentInput = element("diary.comment.input", in: app)
    XCTAssertTrue(commentInput.waitForExistence(timeout: 5))
    commentInput.tap()
    commentInput.typeText("E2E comment")
    dismissKeyboard(in: app)
    let createComment = element("diary.comment.create", in: app)
    XCTAssertTrue(waitForEnabled(createComment))
    createComment.tap()

    let createdComment = element("diary.comment.903", in: app)
    XCTAssertTrue(createdComment.waitForExistence(timeout: 10))
    let createdCommentMenu = element("diary.comment.903.menu", in: app)
    scrollToHittable(createdCommentMenu, in: app, maximumSwipes: 20)
    createdCommentMenu.tap()
    let editCommentAction = app.buttons["수정"]
    XCTAssertTrue(editCommentAction.waitForExistence(timeout: 5))
    editCommentAction.tap()

    let commentEditInput = element("diary.comment.edit.input", in: app)
    XCTAssertTrue(commentEditInput.waitForExistence(timeout: 5))
    commentEditInput.typeText(" E2E edited")
    dismissKeyboard(in: app)
    let submitCommentEdit = element("diary.comment.edit.submit", in: app)
    XCTAssertTrue(waitForEnabled(submitCommentEdit))
    submitCommentEdit.tap()
    XCTAssertTrue(commentEditInput.waitForNonExistence(timeout: 10))
    XCTAssertTrue(createdComment.exists)

    scrollToHittable(createdCommentMenu, in: app, maximumSwipes: 20)
    createdCommentMenu.tap()
    let deleteCommentAction = app.buttons["삭제"]
    XCTAssertTrue(deleteCommentAction.waitForExistence(timeout: 5))
    deleteCommentAction.tap()
    let confirmCommentDeletion = app.buttons["댓글 삭제"]
    XCTAssertTrue(confirmCommentDeletion.waitForExistence(timeout: 5))
    confirmCommentDeletion.tap()
    XCTAssertTrue(createdComment.waitForNonExistence(timeout: 10))

    scrollToTop(in: app)
    let deleteEntry = element("diary.entry.delete", in: app)
    XCTAssertTrue(deleteEntry.waitForExistence(timeout: 5))
    scrollToHittable(deleteEntry, in: app, maximumSwipes: 20, direction: .down)
    deleteEntry.tap()
    let confirmEntryDeletion = app.buttons.matching(
      NSPredicate(
        format: "label == %@ AND identifier != %@",
        "일기 삭제",
        "diary.entry.delete"
      )
    ).firstMatch
    XCTAssertTrue(confirmEntryDeletion.waitForExistence(timeout: 5))
    confirmEntryDeletion.tap()
    XCTAssertTrue(element("diary.detail.loaded", in: app).waitForNonExistence(timeout: 10))
    XCTAssertTrue(element("diary.empty", in: app).waitForExistence(timeout: 10))
  }

  func testDiaryConflictReloadsDetailAndPreservesEditorDraft() {
    let app = launch(scenario: "diaryConflict")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    openDiaryTab(in: app)
    XCTAssertTrue(element("diary.loaded", in: app).waitForExistence(timeout: 5))
    openDiaryDetail(entryID: 501, in: app)

    let editEntry = element("diary.entry.edit", in: app)
    scrollToHittable(editEntry, in: app, maximumSwipes: 20, direction: .down)
    editEntry.tap()
    let content = element("diary.entry.content", in: app)
    XCTAssertTrue(content.waitForExistence(timeout: 5))
    content.tap()
    content.typeText(" E2E conflict attempt")
    dismissKeyboard(in: app)
    let submit = element("diary.entry.submit", in: app)
    XCTAssertTrue(waitForEnabled(submit))
    submit.tap()

    let conflict = app.alerts.firstMatch
    XCTAssertTrue(conflict.waitForExistence(timeout: 5))
    let reload = conflict.buttons.firstMatch
    XCTAssertTrue(reload.waitForExistence(timeout: 5))
    XCTAssertTrue(waitForHittable(reload, timeout: 5))
    reload.tap()
    XCTAssertTrue(conflict.waitForNonExistence(timeout: 5))
    XCTAssertTrue(content.waitForExistence(timeout: 10))
    XCTAssertTrue((content.value as? String)?.contains("E2E conflict attempt") == true)
    XCTAssertTrue(waitForEnabled(submit, timeout: 10))
  }

  func testUnknownDiaryOutcomePreservesDraftUntilExplicitRetry() {
    let app = launch(scenario: "diaryUnknownOutcome")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    XCTAssertFalse(element("relationship.latestDiary", in: app).exists)
    let openComposer = element("relationship.createDiary", in: app)
    guard openComposer.waitForExistence(timeout: 5) else { return XCTFail("Missing diary action") }
    XCTAssertGreaterThanOrEqual(openComposer.frame.height, 44)
    openComposer.tap()

    let content = element("diary.entry.content", in: app)
    XCTAssertTrue(content.waitForExistence(timeout: 5))
    content.tap()
    content.typeText("E2E unknown outcome draft")
    dismissKeyboard(in: app)

    let submit = element("diary.entry.submit", in: app)
    XCTAssertTrue(waitForEnabled(submit))
    submit.tap()

    let recovery = element("diary.mutation.openRecovery", in: app)
    XCTAssertTrue(recovery.waitForExistence(timeout: 10))
    XCTAssertTrue((content.value as? String)?.contains("E2E unknown outcome draft") == true)
    XCTAssertFalse(submit.isEnabled)

    recovery.tap()
    let reload = element("diary.mutation.reloadLatest", in: app)
    XCTAssertTrue(reload.waitForExistence(timeout: 5))
    reload.tap()
    XCTAssertTrue(content.waitForNonExistence(timeout: 10))

    let resume = element("diary.createEntry.open", in: app)
    XCTAssertTrue(resume.waitForExistence(timeout: 10))
    XCTAssertTrue(waitForEnabled(resume, timeout: 10))
    resume.tap()
    XCTAssertTrue(content.waitForExistence(timeout: 5))
    XCTAssertTrue((content.value as? String)?.contains("E2E unknown outcome draft") == true)
    XCTAssertTrue(recovery.waitForExistence(timeout: 5))

    recovery.tap()
    let confirmRetry = element("diary.mutation.confirmRetry", in: app)
    XCTAssertTrue(confirmRetry.waitForExistence(timeout: 5))
    XCTAssertTrue(waitForEnabled(confirmRetry, timeout: 10))
    confirmRetry.tap()

    XCTAssertTrue(waitForEnabled(submit, timeout: 10))
    submit.tap()
    XCTAssertTrue(element("diary.entry.901", in: app).waitForExistence(timeout: 10))
  }

  func testUnknownDiaryEditorOutcomesBlockDismissalUntilExplicitRetry() {
    let app = launch(scenario: "diaryEditorUnknownOutcome")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    openDiaryTab(in: app)
    XCTAssertTrue(element("diary.loaded", in: app).waitForExistence(timeout: 5))
    openDiaryDetail(entryID: 501, in: app)

    let editEntry = element("diary.entry.edit", in: app)
    scrollToHittable(editEntry, in: app, maximumSwipes: 20, direction: .down)
    editEntry.tap()

    let entryContent = element("diary.entry.content", in: app)
    XCTAssertTrue(entryContent.waitForExistence(timeout: 5))
    entryContent.tap()
    entryContent.typeText(" E2E entry unknown draft")
    dismissKeyboard(in: app)

    let entrySubmit = element("diary.entry.submit", in: app)
    XCTAssertTrue(waitForEnabled(entrySubmit))
    entrySubmit.tap()

    let recovery = element("diary.mutation.openRecovery", in: app)
    XCTAssertTrue(recovery.waitForExistence(timeout: 10))
    let entryCancel = app.navigationBars["일기 수정"].buttons["취소"]
    XCTAssertTrue(entryCancel.waitForExistence(timeout: 5))
    XCTAssertFalse(entryCancel.isEnabled)
    XCTAssertFalse(entryContent.isEnabled)
    XCTAssertTrue((entryContent.value as? String)?.contains("E2E entry unknown draft") == true)

    recovery.tap()
    let reloadLatest = element("diary.mutation.reloadLatest", in: app)
    XCTAssertTrue(reloadLatest.waitForExistence(timeout: 5))
    reloadLatest.tap()
    XCTAssertTrue(entryContent.waitForExistence(timeout: 10))
    XCTAssertTrue((entryContent.value as? String)?.contains("E2E entry unknown draft") == true)
    XCTAssertTrue(waitForEnabled(recovery, timeout: 10))
    recovery.tap()
    let confirmRetry = element("diary.mutation.confirmRetry", in: app)
    XCTAssertTrue(confirmRetry.waitForExistence(timeout: 5))
    XCTAssertTrue(waitForEnabled(confirmRetry, timeout: 10))
    confirmRetry.tap()

    XCTAssertTrue(waitForEnabled(entryContent, timeout: 5))
    XCTAssertTrue(waitForEnabled(entrySubmit, timeout: 10))
    entrySubmit.tap()
    XCTAssertTrue(entryContent.waitForNonExistence(timeout: 10))

    let commentMenu = element("diary.comment.602.menu", in: app)
    scrollToHittable(commentMenu, in: app, maximumSwipes: 20)
    commentMenu.tap()
    let editCommentAction = app.buttons["수정"]
    XCTAssertTrue(editCommentAction.waitForExistence(timeout: 5))
    editCommentAction.tap()

    let commentContent = element("diary.comment.edit.input", in: app)
    XCTAssertTrue(commentContent.waitForExistence(timeout: 5))
    commentContent.tap()
    commentContent.typeText(" E2E comment unknown draft")
    dismissKeyboard(in: app)

    let commentSubmit = element("diary.comment.edit.submit", in: app)
    XCTAssertTrue(waitForEnabled(commentSubmit))
    commentSubmit.tap()

    XCTAssertTrue(recovery.waitForExistence(timeout: 10))
    let commentCancel = app.navigationBars["댓글 수정"].buttons["취소"]
    XCTAssertTrue(commentCancel.waitForExistence(timeout: 5))
    XCTAssertFalse(commentCancel.isEnabled)
    XCTAssertFalse(commentContent.isEnabled)
    XCTAssertTrue(
      (commentContent.value as? String)?.contains("E2E comment unknown draft") == true
    )

    recovery.tap()
    XCTAssertTrue(reloadLatest.waitForExistence(timeout: 5))
    reloadLatest.tap()
    XCTAssertTrue(commentContent.waitForExistence(timeout: 10))
    XCTAssertTrue(
      (commentContent.value as? String)?.contains("E2E comment unknown draft") == true
    )
    XCTAssertTrue(waitForEnabled(recovery, timeout: 10))
    recovery.tap()
    XCTAssertTrue(confirmRetry.waitForExistence(timeout: 5))
    XCTAssertTrue(waitForEnabled(confirmRetry, timeout: 10))
    confirmRetry.tap()

    XCTAssertTrue(waitForEnabled(commentContent, timeout: 5))
    XCTAssertTrue(waitForEnabled(commentSubmit, timeout: 10))
    commentSubmit.tap()
    XCTAssertTrue(commentContent.waitForNonExistence(timeout: 10))
    XCTAssertTrue(element("diary.comment.602", in: app).exists)
  }

  func testInconclusiveDiaryEditorOutcomeCanBeAbandonedWithoutRetransmission() {
    let app = launch(scenario: "diaryEditorInconclusiveOutcome")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    openDiaryTab(in: app)
    XCTAssertTrue(element("diary.loaded", in: app).waitForExistence(timeout: 5))
    openDiaryDetail(entryID: 501, in: app)

    let editEntry = element("diary.entry.edit", in: app)
    scrollToHittable(editEntry, in: app, maximumSwipes: 20, direction: .down)
    editEntry.tap()

    let content = element("diary.entry.content", in: app)
    XCTAssertTrue(content.waitForExistence(timeout: 5))
    content.tap()
    content.typeText(" E2E inconclusive local draft")
    dismissKeyboard(in: app)

    let submit = element("diary.entry.submit", in: app)
    XCTAssertTrue(waitForEnabled(submit))
    submit.tap()

    let recovery = element("diary.mutation.openRecovery", in: app)
    XCTAssertTrue(recovery.waitForExistence(timeout: 10))
    XCTAssertFalse(content.isEnabled)
    recovery.tap()
    let reloadLatest = element("diary.mutation.reloadLatest", in: app)
    XCTAssertTrue(reloadLatest.waitForExistence(timeout: 5))
    reloadLatest.tap()

    XCTAssertTrue(content.waitForExistence(timeout: 10))
    XCTAssertFalse(content.isEnabled)
    XCTAssertTrue(waitForEnabled(recovery, timeout: 10))
    recovery.tap()

    let resolveSaved = element("diary.mutation.resolveSaved", in: app)
    let confirmRetry = element("diary.mutation.confirmRetry", in: app)
    let abandon = element("diary.mutation.abandonInconclusive", in: app)
    XCTAssertTrue(resolveSaved.waitForExistence(timeout: 5))
    XCTAssertFalse(resolveSaved.isEnabled)
    XCTAssertFalse(confirmRetry.isEnabled)
    XCTAssertTrue(waitForEnabled(abandon, timeout: 5))
    abandon.tap()

    let confirmAbandon = app.buttons["재전송 없이 초안 정리"]
    XCTAssertTrue(confirmAbandon.waitForExistence(timeout: 5))
    confirmAbandon.tap()

    XCTAssertTrue(content.waitForNonExistence(timeout: 10))
    XCTAssertTrue(
      app.staticTexts["다른 기기에서 먼저 저장된 최신 일기"].waitForExistence(timeout: 10)
    )
    XCTAssertTrue(waitForEnabled(editEntry, timeout: 5))
  }

  func testUnknownDiaryRetryKeepsBufferedPushUntilDraftIsResubmitted() {
    let app = launch(scenario: "diaryEditorUnknownOutcomeWithPush")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    openDiaryTab(in: app)
    XCTAssertTrue(element("diary.loaded", in: app).waitForExistence(timeout: 5))
    openDiaryDetail(entryID: 501, in: app)

    let editEntry = element("diary.entry.edit", in: app)
    scrollToHittable(editEntry, in: app, maximumSwipes: 20, direction: .down)
    editEntry.tap()

    let content = element("diary.entry.content", in: app)
    XCTAssertTrue(content.waitForExistence(timeout: 5))
    content.tap()
    content.typeText(" E2E buffered push draft")
    dismissKeyboard(in: app)

    let submit = element("diary.entry.submit", in: app)
    XCTAssertTrue(waitForEnabled(submit))
    submit.tap()

    let recovery = element("diary.mutation.openRecovery", in: app)
    XCTAssertTrue(recovery.waitForExistence(timeout: 10))
    recovery.tap()
    let reloadLatest = element("diary.mutation.reloadLatest", in: app)
    XCTAssertTrue(reloadLatest.waitForExistence(timeout: 5))
    reloadLatest.tap()

    XCTAssertTrue(content.waitForExistence(timeout: 10))
    XCTAssertTrue(waitForEnabled(recovery, timeout: 10))
    recovery.tap()
    let confirmRetry = element("diary.mutation.confirmRetry", in: app)
    XCTAssertTrue(confirmRetry.waitForExistence(timeout: 5))
    XCTAssertTrue(waitForEnabled(confirmRetry, timeout: 10))
    confirmRetry.tap()

    // The pending notification targets another entry. Manual retry must keep this draft mounted.
    XCTAssertTrue(content.exists)
    XCTAssertTrue(waitForEnabled(submit, timeout: 10))
    submit.tap()

    XCTAssertTrue(content.waitForNonExistence(timeout: 10))
    XCTAssertTrue(element("diary.detail.notFound", in: app).waitForExistence(timeout: 10))
  }

  func testMediaOnlyDiaryUnknownOutcomeComparesLatestAttachmentsBeforeRetry() {
    let app = launch(scenario: "diaryMediaEditorUnknownOutcome")
    enterPIN("0123", participantSlot: 1, in: app)
    XCTAssertTrue(element("relationship.loaded", in: app).waitForExistence(timeout: 5))

    openDiaryTab(in: app)
    XCTAssertTrue(element("diary.loaded", in: app).waitForExistence(timeout: 5))
    openDiaryDetail(entryID: 551, in: app)

    let editEntry = element("diary.entry.edit", in: app)
    scrollToHittable(editEntry, in: app, maximumSwipes: 20, direction: .down)
    editEntry.tap()

    let removePortrait = app.buttons["portrait-flower.jpg 첨부에서 제거"]
    XCTAssertTrue(removePortrait.waitForExistence(timeout: 10))
    scrollToHittable(removePortrait, in: app, maximumSwipes: 20)
    removePortrait.tap()

    let submit = element("diary.entry.submit", in: app)
    scrollToHittable(submit, in: app, maximumSwipes: 20)
    XCTAssertTrue(waitForEnabled(submit))
    submit.tap()

    let recovery = element("diary.mutation.openRecovery", in: app)
    XCTAssertTrue(recovery.waitForExistence(timeout: 10))
    recovery.tap()
    let reloadLatest = element("diary.mutation.reloadLatest", in: app)
    XCTAssertTrue(reloadLatest.waitForExistence(timeout: 5))
    reloadLatest.tap()

    let serverAttachments = element("diary.reconciliation.attachments", in: app)
    XCTAssertTrue(serverAttachments.waitForExistence(timeout: 10))
    scrollToVisible(serverAttachments, in: app, maximumSwipes: 20)
    XCTAssertTrue(app.staticTexts["서버에서 다시 읽은 첨부"].exists)
    XCTAssertTrue(app.staticTexts["4개"].exists)

    XCTAssertTrue(waitForEnabled(recovery, timeout: 10))
    recovery.tap()
    let resolveSaved = element("diary.mutation.resolveSaved", in: app)
    let confirmRetry = element("diary.mutation.confirmRetry", in: app)
    XCTAssertTrue(resolveSaved.waitForExistence(timeout: 5))
    XCTAssertFalse(resolveSaved.isEnabled)
    XCTAssertTrue(waitForEnabled(confirmRetry, timeout: 5))
    confirmRetry.tap()

    XCTAssertTrue(waitForEnabled(submit, timeout: 10))
    submit.tap()
    XCTAssertTrue(element("diary.entry.content", in: app).waitForNonExistence(timeout: 10))
  }

  private func launch(scenario: String) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = [Self.scenarioArgument, scenario]
    app.launch()

    XCTAssertTrue(element("loginOptions.screen", in: app).waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts[Self.header].waitForExistence(timeout: 5))
    return app
  }

  private func enterPIN(
    _ value: String,
    participantSlot: Int,
    in app: XCUIApplication
  ) {
    XCTAssertTrue(element("loginOptions.loaded", in: app).waitForExistence(timeout: 10))
    let participant = element("loginOptions.participant.\(participantSlot)", in: app)
    XCTAssertTrue(participant.waitForExistence(timeout: 10))
    scrollToHittable(participant, in: app, maximumSwipes: 20)
    participant.tap()
    submitPIN(value, in: app)
  }

  private func openRelationshipScoreComposer(in app: XCUIApplication) {
    let openComposer = element("relationship.editScore.open", in: app)
    XCTAssertTrue(openComposer.waitForExistence(timeout: 5))
    scrollToHittable(openComposer, in: app, maximumSwipes: 20)
    openComposer.tap()
    XCTAssertTrue(element("relationship.composer", in: app).waitForExistence(timeout: 5))
  }

  private func openDiaryTab(in app: XCUIApplication) {
    let diaryTab = app.tabBars.buttons["일기"]
    XCTAssertTrue(diaryTab.waitForExistence(timeout: 5))
    diaryTab.tap()
    XCTAssertTrue(element("diary.screen", in: app).waitForExistence(timeout: 5))
  }

  private func openDiaryDetail(entryID: Int64, in app: XCUIApplication) {
    let conversation = element("diary.entry.\(entryID).open", in: app)
    scrollToHittable(conversation, in: app, maximumSwipes: 20)
    conversation.tap()
    XCTAssertTrue(element("diary.detail.loaded", in: app).waitForExistence(timeout: 5))
  }

  private func lockSessionFromSettings(in app: XCUIApplication) {
    let settingsTab = app.tabBars.buttons["설정"]
    XCTAssertTrue(settingsTab.waitForExistence(timeout: 5))
    settingsTab.tap()
    XCTAssertTrue(element("settings.screen", in: app).waitForExistence(timeout: 5))

    let lock = element("settings.lock", in: app)
    XCTAssertTrue(lock.waitForExistence(timeout: 5))
    lock.tap()
    let confirm = element("settings.lock.confirm", in: app)
    XCTAssertTrue(confirm.waitForExistence(timeout: 5))
    confirm.tap()
  }

  private func closeCleanSheet(in app: XCUIApplication) {
    let cancel = app.navigationBars.buttons.firstMatch
    XCTAssertTrue(cancel.waitForExistence(timeout: 5))
    cancel.tap()
    XCTAssertTrue(element("relationship.composer", in: app).waitForNonExistence(timeout: 5))
  }

  /// A complete 4-digit PIN submits itself, so there is no keyboard dismissal and no button tap
  /// here — the fourth keystroke IS the submit. Asserting on the keyboard would race the rejection
  /// path, which deliberately brings the keyboard straight back for the retype, so callers assert
  /// whatever their scenario expects next instead.
  private func submitPIN(_ value: String, in app: XCUIApplication) {
    let pin = element("authentication.pin", in: app)
    XCTAssertTrue(pin.waitForExistence(timeout: 5))
    scrollToHittable(pin, in: app, maximumSwipes: 20)
    pin.tap()
    pin.typeText(value)
  }

  private func waitForEnabled(_ target: XCUIElement, timeout: TimeInterval = 10) -> Bool {
    let expectation = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "enabled == true"),
      object: target
    )
    return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
  }

  private func waitForHittable(_ target: XCUIElement, timeout: TimeInterval = 10) -> Bool {
    let expectation = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "hittable == true"),
      object: target
    )
    return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
  }

  private func remainsHittable(
    _ target: XCUIElement,
    for duration: TimeInterval = 0.5
  ) -> Bool {
    guard target.isHittable else { return false }

    let losesHittability = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "hittable == false"),
      object: target
    )
    losesHittability.isInverted = true
    return XCTWaiter.wait(for: [losesHittability], timeout: duration) == .completed
  }

  private func scrollToHittable(
    _ target: XCUIElement,
    in app: XCUIApplication,
    maximumSwipes: Int = 8,
    direction: ScrollDirection = .up,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    for attempt in 0...maximumSwipes {
      if remainsHittable(target) { return }
      guard attempt < maximumSwipes else { break }

      switch direction {
      case .up:
        app.swipeUp()
      case .down:
        app.swipeDown()
      }
    }
    XCTFail(
      "Element did not become stably hittable after \(maximumSwipes) swipes",
      file: file,
      line: line
    )
  }

  private func scrollToTop(in app: XCUIApplication, maximumSwipes: Int = 12) {
    for _ in 0..<maximumSwipes {
      app.swipeDown()
    }
  }

  /// Messenger-style dismissal: tap the warm background in the gutter beside the content column.
  /// Cards, buttons and the composer keep their own taps, so this point stays outside the content
  /// column (inset by `WoorisaiSpacing.screenGutter`), below any navigation bar, and well above the
  /// keyboard — which grows tall enough at accessibility text sizes to swallow a mid-screen tap.
  private func tapWarmBackground(in app: XCUIApplication) {
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.22)).tap()
  }

  private func dismissKeyboard(in app: XCUIApplication) {
    let keyboard = app.keyboards.firstMatch
    XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
    tapWarmBackground(in: app)
    XCTAssertTrue(keyboard.waitForNonExistence(timeout: 10))
  }

  private func scrollToVisible(
    _ target: XCUIElement,
    in app: XCUIApplication,
    maximumSwipes: Int = 8,
    direction: ScrollDirection = .up
  ) {
    for _ in 0..<maximumSwipes {
      if target.exists, target.frame.intersects(app.frame) { break }
      switch direction {
      case .up:
        app.swipeUp()
      case .down:
        app.swipeDown()
      }
    }
    XCTAssertTrue(target.exists)
    XCTAssertTrue(target.frame.intersects(app.frame))
  }

  private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
    app.descendants(matching: .any).matching(identifier: identifier).firstMatch
  }

  private func assertSquareMediaTilesAndViewerRoundTrips(
    _ fixtures: [MediaFixture],
    within container: XCUIElement,
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    for fixture in fixtures {
      let inline = container.descendants(matching: .any).matching(
        identifier: "media.inline.\(fixture.id)"
      ).firstMatch
      XCTAssertTrue(inline.waitForExistence(timeout: 10), file: file, line: line)
      scrollToVisible(inline, in: app, maximumSwipes: 20)

      let preview = container.descendants(matching: .button).matching(
        NSPredicate(format: "label CONTAINS %@", fixture.fileName)
      ).firstMatch
      XCTAssertTrue(preview.waitForExistence(timeout: 10), file: file, line: line)
      scrollToHittable(preview, in: app, maximumSwipes: 20)
      XCTAssertTrue(waitForEnabled(preview, timeout: 10), file: file, line: line)
      XCTAssertEqual(
        preview.frame.width,
        preview.frame.height,
        accuracy: 3,
        file: file,
        line: line
      )

      preview.tap()
      let viewer = element("media.viewer", in: app)
      XCTAssertTrue(viewer.waitForExistence(timeout: 10), file: file, line: line)
      XCTAssertTrue(
        waitForAspectRatio(
          viewer,
          expected: fixture.expectedViewerAspectRatio,
          timeout: 5
        ),
        "\(fixture.fileName) viewer must preserve its source aspect ratio",
        file: file,
        line: line
      )
      assertContainedHorizontally(viewer, in: app, file: file, line: line)
      XCTAssertLessThanOrEqual(viewer.frame.height, app.frame.height + 1, file: file, line: line)
      let close = element("media.viewer.close", in: app)
      XCTAssertTrue(close.waitForExistence(timeout: 5), file: file, line: line)
      close.tap()
      XCTAssertTrue(viewer.waitForNonExistence(timeout: 5), file: file, line: line)
    }
  }

  /// Opening any tile in a group must reach the rest by swiping.
  ///
  /// The viewer used to belong to the tile, so it only ever held the one attachment it was handed
  /// and every photo in a group cost a close and a re-open. This asserts the group — not the file
  /// — is what the viewer moves through, in both directions, without being dismissed on the way.
  private func assertViewerPagesAcrossTheWholeGroup(
    _ fixtures: [MediaFixture],
    within container: XCUIElement,
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    guard let first = fixtures.first, fixtures.count > 1 else {
      XCTFail("Paging needs a group of at least two attachments", file: file, line: line)
      return
    }

    let entry = container.descendants(matching: .button).matching(
      NSPredicate(format: "label CONTAINS %@", first.fileName)
    ).firstMatch
    XCTAssertTrue(entry.waitForExistence(timeout: 10), file: file, line: line)
    scrollToHittable(entry, in: app, maximumSwipes: 20)
    XCTAssertTrue(waitForEnabled(entry, timeout: 10), file: file, line: line)
    entry.tap()

    let position = element("media.viewer.position", in: app)
    XCTAssertTrue(position.waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertEqual(
      position.label,
      "첨부 \(fixtures.count)개 중 1번째",
      file: file,
      line: line
    )

    for expected in 2...fixtures.count {
      app.swipeLeft()
      XCTAssertTrue(
        waitForLabel(position, equalTo: "첨부 \(fixtures.count)개 중 \(expected)번째"),
        "A swipe must advance the viewer to attachment \(expected) instead of closing it",
        file: file,
        line: line
      )
    }

    for expected in stride(from: fixtures.count - 1, through: 1, by: -1) {
      app.swipeRight()
      XCTAssertTrue(
        waitForLabel(position, equalTo: "첨부 \(fixtures.count)개 중 \(expected)번째"),
        "Paging back must reach attachment \(expected)",
        file: file,
        line: line
      )
    }

    let close = element("media.viewer.close", in: app)
    XCTAssertTrue(close.waitForExistence(timeout: 5), file: file, line: line)
    close.tap()
    XCTAssertTrue(position.waitForNonExistence(timeout: 5), file: file, line: line)
  }

  /// A group holding both kinds must keep every attachment and page across them.
  ///
  /// The inline layout used to choose the video shape whenever any video was present, and that
  /// shape renders only the first attachment — so a mixed group silently lost its neighbours
  /// before the viewer was ever involved. The fixture puts the video between two photos so a
  /// regression drops attachments on both sides of it.
  private func assertMixedGroupKeepsEveryAttachmentAndPagesAcrossKinds(
    within container: XCUIElement,
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let fileNames = [
      "mixed-portrait-walk.jpg",
      "mixed-memory.mp4",
      "mixed-square-snack.jpg",
    ]

    for fileName in fileNames {
      let tile = container.descendants(matching: .button).matching(
        NSPredicate(format: "label CONTAINS %@", fileName)
      ).firstMatch
      XCTAssertTrue(
        tile.waitForExistence(timeout: 10),
        "\(fileName) must survive a group that also holds the other kind",
        file: file,
        line: line
      )
      scrollToHittable(tile, in: app, maximumSwipes: 20)
      XCTAssertEqual(tile.frame.width, tile.frame.height, accuracy: 3, file: file, line: line)
    }

    let entry = container.descendants(matching: .button).matching(
      NSPredicate(format: "label CONTAINS %@", fileNames[0])
    ).firstMatch
    scrollToHittable(entry, in: app, maximumSwipes: 20)
    XCTAssertTrue(waitForEnabled(entry, timeout: 10), file: file, line: line)
    entry.tap()

    let position = element("media.viewer.position", in: app)
    XCTAssertTrue(position.waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertEqual(position.label, "첨부 3개 중 1번째", file: file, line: line)

    // Save, position and close share one row over an arbitrary photo. Overlapping chrome would
    // put a control under another exactly where the user reaches for it.
    let close = element("media.viewer.close", in: app)
    XCTAssertTrue(close.waitForExistence(timeout: 5), file: file, line: line)
    XCTAssertFalse(
      position.frame.intersects(close.frame),
      "The position counter must not sit under the close button",
      file: file,
      line: line
    )
    let save = element("media.viewer.save", in: app)
    if save.waitForExistence(timeout: 10) {
      XCTAssertFalse(
        position.frame.intersects(save.frame),
        "The position counter must not sit under the save button",
        file: file,
        line: line
      )
      XCTAssertFalse(
        save.frame.intersects(close.frame),
        "Save and close must not overlap",
        file: file,
        line: line
      )
    }

    app.swipeLeft()
    XCTAssertTrue(
      waitForLabel(position, equalTo: "첨부 3개 중 2번째"),
      "A swipe must reach the video sitting between two photos",
      file: file,
      line: line
    )
    XCTAssertTrue(
      element("media.videoViewer.player", in: app).waitForExistence(timeout: 20),
      "The video page must prepare its player once it becomes the current page",
      file: file,
      line: line
    )

    app.swipeLeft()
    XCTAssertTrue(
      waitForLabel(position, equalTo: "첨부 3개 중 3번째"),
      "Paging past a video must continue to the photo after it",
      file: file,
      line: line
    )

    close.tap()
    XCTAssertTrue(position.waitForNonExistence(timeout: 5), file: file, line: line)
  }

  private func assertVideoViewerRoundTrips(
    attachmentID: String,
    fileName: String,
    within container: XCUIElement,
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let inline = container.descendants(matching: .any).matching(
      identifier: "media.inline.\(attachmentID)"
    ).firstMatch
    scrollToVisible(inline, in: app, maximumSwipes: 20)

    let preview = container.descendants(matching: .button).matching(
      NSPredicate(format: "label CONTAINS %@", fileName)
    ).firstMatch
    XCTAssertTrue(preview.waitForExistence(timeout: 10), file: file, line: line)
    scrollToHittable(preview, in: app, maximumSwipes: 20)
    XCTAssertEqual(
      preview.frame.width / preview.frame.height,
      16 / 9,
      accuracy: 0.08,
      file: file,
      line: line
    )

    for roundTrip in 1...2 {
      preview.tap()
      let viewer = element("media.videoViewer", in: app)
      XCTAssertTrue(
        viewer.waitForExistence(timeout: 10),
        "The private video viewer must appear on round trip \(roundTrip)",
        file: file,
        line: line
      )
      let player = element("media.videoViewer.player", in: app)
      XCTAssertTrue(player.waitForExistence(timeout: 5), file: file, line: line)
      let playPause = element("media.videoViewer.playPause", in: app)
      XCTAssertTrue(playPause.waitForExistence(timeout: 5), file: file, line: line)
      let progress = element("media.videoViewer.progress", in: app)
      XCTAssertTrue(progress.waitForExistence(timeout: 5), file: file, line: line)
      let close = element("media.viewer.close", in: app)
      XCTAssertTrue(close.waitForExistence(timeout: 5), file: file, line: line)

      XCTAssertEqual(progress.label, "동영상 재생 진행", file: file, line: line)
      XCTAssertTrue(
        waitForSemanticPlaybackDurationReady(progress, timeout: 5),
        file: file,
        line: line
      )
      let initialValue = semanticPlaybackValue(of: progress)
      XCTAssertNotNil(initialValue, file: file, line: line)
      playPause.tap()
      XCTAssertTrue(
        waitForLabel(playPause, equalTo: "동영상 일시 정지"),
        file: file,
        line: line
      )
      XCTAssertTrue(
        waitForSemanticPlaybackValueChange(
          progress,
          from: initialValue ?? "",
          timeout: 5
        ),
        "The fixture video must decode and advance on round trip \(roundTrip)",
        file: file,
        line: line
      )

      if roundTrip == 1 {
        playPause.tap()
        XCTAssertTrue(
          waitForLabel(playPause, equalTo: "동영상 재생"),
          file: file,
          line: line
        )
        let pausedValue = semanticPlaybackValue(of: progress)
        XCTAssertNotNil(pausedValue, file: file, line: line)
        XCTAssertTrue(
          accessibilityValueRemains(
            progress,
            equalTo: pausedValue ?? "",
            duration: 0.6
          ),
          "Progress must stop when the user pauses playback",
          file: file,
          line: line
        )

        playPause.tap()
        XCTAssertTrue(
          waitForLabel(playPause, equalTo: "동영상 일시 정지"),
          file: file,
          line: line
        )
        XCTAssertTrue(
          waitForSemanticPlaybackValueChange(
            progress,
            from: pausedValue ?? "",
            timeout: 5
          ),
          "Progress must resume after the user starts playback again",
          file: file,
          line: line
        )

        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 5), file: file, line: line)
        XCTAssertFalse(viewer.exists, file: file, line: line)
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5), file: file, line: line)
        XCTAssertTrue(viewer.waitForExistence(timeout: 10), file: file, line: line)
        XCTAssertTrue(close.waitForExistence(timeout: 10), file: file, line: line)
        XCTAssertEqual(playPause.label, "동영상 재생", file: file, line: line)
        let backgroundPausedValue = semanticPlaybackValue(of: progress)
        XCTAssertNotNil(backgroundPausedValue, file: file, line: line)
        XCTAssertTrue(
          accessibilityValueRemains(
            progress,
            equalTo: backgroundPausedValue ?? "",
            duration: 0.6
          ),
          "Progress must stay stopped after returning from the background",
          file: file,
          line: line
        )

        playPause.tap()
        XCTAssertTrue(
          waitForLabel(playPause, equalTo: "동영상 일시 정지"),
          "Playback must actually resume after returning from the background",
          file: file,
          line: line
        )
        XCTAssertTrue(
          waitForSemanticPlaybackValueChange(
            progress,
            from: backgroundPausedValue ?? "",
            timeout: 5
          ),
          "Progress must advance after background-paused playback resumes",
          file: file,
          line: line
        )

        XCTAssertTrue(
          waitForLabel(playPause, equalTo: "동영상 재생", timeout: 7),
          "The deterministic fixture must reach its natural end",
          file: file,
          line: line
        )
        let completedValue = semanticPlaybackValue(of: progress)
        XCTAssertNotNil(completedValue, file: file, line: line)

        playPause.tap()
        let restartedValue = waitForPlaybackRestart(
          progress,
          from: completedValue ?? "",
          timeout: 3
        )
        XCTAssertNotNil(
          restartedValue,
          "Replay must seek back near zero instead of remaining at the end "
            + "(completed: \(completedValue ?? "missing"), observed: "
            + "\(semanticPlaybackValue(of: progress) ?? "missing"))",
          file: file,
          line: line
        )
        XCTAssertTrue(
          playPause.label == "동영상 일시 정지" || waitForLabel(playPause, equalTo: "동영상 일시 정지"),
          file: file,
          line: line
        )
        XCTAssertTrue(
          waitForPlaybackAdvanceNearBeginning(
            progress,
            from: restartedValue ?? "",
            before: completedValue ?? "",
            timeout: 5
          ),
          "Replay must continue advancing after it seeks to the beginning",
          file: file,
          line: line
        )
      }

      XCTAssertTrue(close.isHittable, "Close unavailable on round trip \(roundTrip)", file: file, line: line)
      close.tap()
      XCTAssertTrue(
        viewer.waitForNonExistence(timeout: 5),
        "Round trip \(roundTrip): close remains=\(close.exists), player remains=\(player.exists)",
        file: file, line: line
      )
      XCTAssertTrue(inline.waitForExistence(timeout: 10), file: file, line: line)
      scrollToHittable(preview, in: app, maximumSwipes: 20)
    }
  }

  private func assertContainedHorizontally(
    _ element: XCUIElement,
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let tolerance: CGFloat = 1
    XCTAssertGreaterThanOrEqual(
      element.frame.minX,
      app.frame.minX - tolerance,
      file: file,
      line: line
    )
    XCTAssertLessThanOrEqual(element.frame.maxX, app.frame.maxX + tolerance, file: file, line: line)
  }

  private func waitForAspectRatio(
    _ target: XCUIElement,
    expected: CGFloat,
    timeout: TimeInterval
  ) -> Bool {
    let expectation = XCTNSPredicateExpectation(
      predicate: NSPredicate { object, _ in
        guard let element = object as? XCUIElement, element.exists else { return false }
        let frame = element.frame
        guard frame.width > 1, frame.height > 1 else { return false }
        return abs((frame.width / frame.height) - expected) <= 0.08
      },
      object: target
    )
    return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
  }

  private func waitForLabel(
    _ target: XCUIElement,
    equalTo expectedLabel: String,
    timeout: TimeInterval = 5
  ) -> Bool {
    let expectation = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "label == %@", expectedLabel),
      object: target
    )
    return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
  }

  private func semanticPlaybackValue(of target: XCUIElement) -> String? {
    guard target.exists, let value = target.value as? String,
      value.contains("현재"), value.contains("전체"), value.contains("초")
    else {
      return nil
    }
    return value
  }

  private func waitForSemanticPlaybackDurationReady(
    _ target: XCUIElement,
    timeout: TimeInterval
  ) -> Bool {
    let expectation = XCTNSPredicateExpectation(
      predicate: NSPredicate { object, _ in
        guard let element = object as? XCUIElement,
          element.exists,
          let value = element.value as? String
        else {
          return false
        }
        return value.contains("현재") && value.contains("전체") && value.contains("초")
          && !value.contains("확인 중")
      },
      object: target
    )
    return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
  }

  private func waitForSemanticPlaybackValueChange(
    _ target: XCUIElement,
    from initialValue: String,
    timeout: TimeInterval
  ) -> Bool {
    guard let initialPosition = playbackPosition(in: initialValue) else { return false }
    let expectation = XCTNSPredicateExpectation(
      predicate: NSPredicate { object, _ in
        guard let element = object as? XCUIElement,
          element.exists,
          let value = element.value as? String
        else {
          return false
        }
        return self.playbackPosition(in: value).map { $0 != initialPosition } ?? false
      },
      object: target
    )
    return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
  }

  private func playbackPosition(in accessibilityValue: String) -> String? {
    guard let separator = accessibilityValue.range(of: ", 전체") else { return nil }
    return String(accessibilityValue[..<separator.lowerBound])
  }

  private func waitForPlaybackRestart(
    _ target: XCUIElement,
    from completedValue: String,
    timeout: TimeInterval
  ) -> String? {
    guard let completedSeconds = playbackSeconds(in: completedValue), completedSeconds > 0 else {
      return nil
    }
    // Keep the first post-seek sample. Re-reading after waiting for the button label
    // can cross the midpoint of this short clip on a busy simulator.
    let deadline = ContinuousClock.now + .seconds(timeout)
    repeat {
      if let value = semanticPlaybackValue(of: target),
        let seconds = playbackSeconds(in: value), seconds < completedSeconds / 2
      {
        return value
      }
      RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
    } while ContinuousClock.now < deadline
    return nil
  }

  private func playbackSeconds(in accessibilityValue: String) -> Double? {
    guard var position = playbackPosition(in: accessibilityValue),
      position.hasPrefix("현재 "), position.hasSuffix("초")
    else {
      return nil
    }
    position.removeFirst("현재 ".count)
    position.removeLast("초".count)
    let components = position.components(separatedBy: "분 ")
    if components.count == 2,
      let minutes = Double(components[0]),
      let seconds = Double(components[1])
    {
      return minutes * 60 + seconds
    }
    return Double(position)
  }

  private func waitForPlaybackAdvanceNearBeginning(
    _ target: XCUIElement,
    from restartedValue: String,
    before completedValue: String,
    timeout: TimeInterval
  ) -> Bool {
    guard let restartedSeconds = playbackSeconds(in: restartedValue),
      let completedSeconds = playbackSeconds(in: completedValue),
      restartedSeconds < completedSeconds / 2
    else {
      return false
    }
    let expectation = XCTNSPredicateExpectation(
      predicate: NSPredicate { object, _ in
        guard let element = object as? XCUIElement,
          element.exists,
          let value = element.value as? String,
          let seconds = self.playbackSeconds(in: value)
        else {
          return false
        }
        return seconds > restartedSeconds && seconds < completedSeconds * 0.75
      },
      object: target
    )
    return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
  }

  private func accessibilityValueRemains(
    _ target: XCUIElement,
    equalTo expectedValue: String,
    duration: TimeInterval
  ) -> Bool {
    let expectation = XCTNSPredicateExpectation(
      predicate: NSPredicate { object, _ in
        guard let element = object as? XCUIElement,
          element.exists,
          let value = element.value as? String
        else {
          return true
        }
        return value != expectedValue
      },
      object: target
    )
    expectation.isInverted = true
    return XCTWaiter.wait(for: [expectation], timeout: duration) == .completed
  }

  private struct MediaFixture {
    let id: String
    let fileName: String
    let expectedViewerAspectRatio: CGFloat
  }

  private enum ScrollDirection {
    case up
    case down
  }
}
