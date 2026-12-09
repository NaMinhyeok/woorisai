import Foundation
import Testing
import WoorisaiAPI

@testable import Woorisai

@MainActor
struct RelationshipModelTests {
  @Test
  func loadsScoresAndHistoryAndRejectsUnchangedTargetLocally() async {
    let service = RelationshipServiceFake()
    let model = RelationshipModel(service: service)

    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    #expect(model.scores == RelationshipFixtures.scores)
    #expect(model.changes == [RelationshipFixtures.change])
    #expect(!model.canCreateScoreChange(targetScore: 70))
    #expect(model.canCreateScoreChange(targetScore: 71))
    #expect(model.canCreateScoreChange(targetScore: 3_000_000_000))

    model.createScoreChange(targetScore: 70, reason: "같은 점수")

    #expect(model.scoreSubmissionState == .failed)
    #expect(model.notice == "현재 점수와 다른 점수를 선택해 주세요.")
    #expect(await service.scoreCreateCount == 0)
  }

  @Test
  func invalidMediaBearingDraftIsRejectedBeforeSubmissionOwnershipTransfers() async {
    let service = RelationshipServiceFake()
    let model = RelationshipModel(service: service)
    let uploadID = UUID(uuidString: "00000000-0000-0000-0000-000000000091")!
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    let scoreAccepted = model.createScoreChange(
      targetScore: 75,
      reason: String(repeating: "가", count: 201),
      mediaUploadIDs: [uploadID]
    )
    let commentAccepted = model.createComment(
      scoreChangeID: RelationshipFixtures.change.id,
      content: String(repeating: "나", count: 501),
      mediaUploadIDs: [uploadID]
    )

    #expect(!scoreAccepted)
    #expect(!commentAccepted)
    #expect(await service.scoreCreateCount == 0)
    #expect(await service.commentCreateCount == 0)
  }

  @Test
  func conflictDoesNotRetryCreateAndReloadsOnlyAfterExplicitAction() async {
    let service = RelationshipServiceFake(scoreWrite: .conflict)
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    model.createScoreChange(targetScore: 75, reason: "새 점수")
    await relationshipExpectEventually { model.conflict == .scoreChange }

    #expect(model.rejectedMediaMutation == .scoreChange)
    #expect(await service.scoreCreateCount == 1)
    #expect(await service.scoreLoadCount == 1)
    #expect(await service.historyLoadCount == 1)

    model.reloadAfterConflict()
    await relationshipExpectEventually {
      let loadCount = await service.scoreLoadCount
      return model.loadState == .loaded && loadCount == 2
    }

    #expect(await service.scoreCreateCount == 1)
    #expect(await service.historyLoadCount == 2)
    #expect(model.conflict == nil)
  }

  @Test
  func ambiguousWriteFailureIsIssuedOnceWithoutAutomaticRetry() async {
    let service = RelationshipServiceFake(scoreWrite: .transport)
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    model.createScoreChange(targetScore: 75, reason: "새 점수")
    await relationshipExpectEventually { model.scoreSubmissionState == .failed }
    try? await Task.sleep(for: .milliseconds(30))

    #expect(await service.scoreCreateCount == 1)
    #expect(model.scoreOutcomeRequiresConfirmation)
    #expect(model.notice?.contains("재전송을 잠갔어요") == true)

    #expect(!model.createScoreChange(targetScore: 75, reason: "확인 전 재시도"))
    #expect(await service.scoreCreateCount == 1)
    #expect(!model.confirmUnknownScoreOutcomeForRetry())

    model.inspectUnknownScoreOutcome()
    await relationshipExpectEventually {
      model.scoreOutcomeInspectionState == .loaded
    }
    #expect(model.canRetryUnknownScoreOutcome)
    #expect(model.confirmUnknownScoreOutcomeForRetry())
    #expect(model.hasProtectedManualRetryDraft)
    #expect(model.createScoreChange(targetScore: 75, reason: "확인 후 재시도"))
    #expect(!model.hasProtectedManualRetryDraft)
    await relationshipExpectEventually { await service.scoreCreateCount == 2 }
  }

  @Test
  func scoreUnknownOutcomeRequiresExactSubmittedHistoryBeforeResolvingAsCommitted() async {
    let service = RelationshipServiceFake(
      scoreWrite: .transport,
      scoreOutcomeRead: .committed
    )
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    #expect(model.createScoreChange(targetScore: 75, reason: "새 점수"))
    await relationshipExpectEventually { model.scoreOutcomeRequiresConfirmation }
    model.inspectUnknownScoreOutcome()
    await relationshipExpectEventually { model.scoreOutcomeInspectionState == .loaded }

    #expect(model.scoreOutcomeInspectionResult == .committed)
    #expect(model.canResolveUnknownScoreOutcomeAsCommitted)
    #expect(!model.canRetryUnknownScoreOutcome)
    #expect(!model.confirmUnknownScoreOutcomeForRetry())
    #expect(model.resolveUnknownScoreOutcomeAsCommitted())
    #expect(await service.scoreCreateCount == 1)
  }

  @Test
  func interveningScoreWriteNeverEnablesBlindRetry() async {
    let service = RelationshipServiceFake(
      scoreWrite: .transport,
      scoreOutcomeRead: .intervening
    )
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    #expect(model.createScoreChange(targetScore: 75, reason: "새 점수"))
    await relationshipExpectEventually { model.scoreOutcomeRequiresConfirmation }
    model.inspectUnknownScoreOutcome()
    await relationshipExpectEventually { model.scoreOutcomeInspectionState == .loaded }

    #expect(model.scoreOutcomeInspectionResult == .inconclusive)
    #expect(!model.canResolveUnknownScoreOutcomeAsCommitted)
    #expect(!model.canRetryUnknownScoreOutcome)
    #expect(!model.confirmUnknownScoreOutcomeForRetry())
    #expect(model.abandonInconclusiveUnknownScoreOutcome())
    #expect(await service.scoreCreateCount == 1)
  }

  @Test
  func scoreCancellationIsTreatedAsAmbiguousInsteadOfLeavingSubmissionStuck() async {
    let service = RelationshipServiceFake(scoreWrite: .cancellation)
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    #expect(model.createScoreChange(targetScore: 75, reason: "응답이 중단된 점수"))
    await relationshipExpectEventually { model.scoreSubmissionState == .failed }

    #expect(await service.scoreCreateCount == 1)
    #expect(model.scoreOutcomeRequiresConfirmation)
    #expect(model.scoreOutcomeInspectionState == .idle)
    #expect(model.notice?.contains("재전송을 잠갔어요") == true)
  }

  @Test
  func commentConflictReloadsThreadOnlyAfterExplicitAction() async {
    let service = RelationshipServiceFake(commentWrite: .conflict)
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.threadState == .loaded }

    model.createComment(scoreChangeID: RelationshipFixtures.change.id, content: "새 댓글")
    await relationshipExpectEventually {
      model.conflict == .comment(scoreChangeID: RelationshipFixtures.change.id)
    }

    #expect(
      model.rejectedMediaMutation
        == .comment(scoreChangeID: RelationshipFixtures.change.id)
    )
    #expect(await service.commentCreateCount == 1)
    #expect(await service.threadLoadCount == 1)

    model.reloadAfterConflict()
    await relationshipExpectEventually {
      let loadCount = await service.threadLoadCount
      return model.threadState == .loaded && loadCount == 2
    }
    #expect(await service.commentCreateCount == 1)
  }

  @Test
  func dismissingConflictReloadsKnownStaleScoreAndThreadSnapshots() async {
    let scoreService = RelationshipServiceFake(scoreWrite: .conflict)
    let scoreModel = RelationshipModel(service: scoreService)
    scoreModel.loadIfNeeded()
    await relationshipExpectEventually { scoreModel.loadState == .loaded }
    scoreModel.createScoreChange(targetScore: 75, reason: "경합한 점수")
    await relationshipExpectEventually { scoreModel.conflict == .scoreChange }

    scoreModel.dismissConflict()

    #expect(scoreModel.conflict == nil)
    #expect(scoreModel.loadState == .loading)
    await relationshipExpectEventually {
      await scoreService.scoreLoadCount == 2 && scoreModel.loadState == .loaded
    }

    let commentService = RelationshipServiceFake(commentWrite: .conflict)
    let commentModel = RelationshipModel(service: commentService)
    commentModel.loadIfNeeded()
    await relationshipExpectEventually { commentModel.loadState == .loaded }
    commentModel.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { commentModel.threadState == .loaded }
    commentModel.createComment(
      scoreChangeID: RelationshipFixtures.change.id,
      content: "경합한 댓글"
    )
    await relationshipExpectEventually {
      commentModel.conflict == .comment(scoreChangeID: RelationshipFixtures.change.id)
    }

    commentModel.dismissConflict()

    #expect(commentModel.conflict == nil)
    #expect(commentModel.selectedThread == RelationshipFixtures.thread)
    #expect(commentModel.threadState == .loaded)
    await relationshipExpectEventually {
      await commentService.threadLoadCount == 2 && commentModel.threadState == .loaded
    }
  }

  @Test
  func commentTransportFailureIsVisibleAndNotAutomaticallyRetried() async {
    let service = RelationshipServiceFake(commentWrite: .transport)
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.threadState == .loaded }

    model.createComment(scoreChangeID: RelationshipFixtures.change.id, content: "새 댓글")
    await relationshipExpectEventually { model.commentSubmissionState == .failed }
    try? await Task.sleep(for: .milliseconds(30))

    #expect(await service.commentCreateCount == 1)
    #expect(model.commentOutcomeRequiresConfirmation)
    #expect(
      !model.createComment(
        scoreChangeID: RelationshipFixtures.change.id,
        content: "확인 없는 중복 댓글"
      )
    )
    #expect(await service.commentCreateCount == 1)
    #expect(
      model.commentNotice(for: RelationshipFixtures.change.id)?
        .contains("재전송을 잠갔어요") == true
    )

    model.inspectUnknownCommentOutcome(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually {
      model.commentOutcomeInspectionState == .loaded
        && model.threadState == .loaded
    }
    #expect(
      model.confirmUnknownCommentOutcomeForRetry(scoreChangeID: RelationshipFixtures.change.id))
    #expect(model.hasProtectedManualRetryDraft)
    #expect(
      model.createComment(
        scoreChangeID: RelationshipFixtures.change.id,
        content: "확인 후 재시도"
      )
    )
    #expect(!model.hasProtectedManualRetryDraft)
    await relationshipExpectEventually { await service.commentCreateCount == 2 }
  }

  @Test
  func commentUnknownOutcomeMatchesImmutableContentAndNewCommentIdentity() async {
    let service = RelationshipServiceFake(
      commentWrite: .transport,
      commentOutcomeRead: .committed
    )
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.threadState == .loaded }

    #expect(
      model.createComment(
        scoreChangeID: RelationshipFixtures.change.id,
        content: "  새 댓글  "
      )
    )
    await relationshipExpectEventually { model.commentOutcomeRequiresConfirmation }
    model.inspectUnknownCommentOutcome(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.commentOutcomeInspectionState == .loaded }

    #expect(model.commentOutcomeInspectionResult == .committed)
    #expect(
      model.canResolveUnknownCommentOutcomeAsCommitted(
        for: RelationshipFixtures.change.id
      )
    )
    #expect(!model.canRetryUnknownCommentOutcome(for: RelationshipFixtures.change.id))
    #expect(
      model.resolveUnknownCommentOutcomeAsCommitted(
        scoreChangeID: RelationshipFixtures.change.id
      )
    )
    #expect(await service.commentCreateCount == 1)
  }

  @Test
  func unknownScoreOutcomeCanBeAbandonedWithoutInspection() async {
    // Offline escape guarantee: abandon must work even when the inspection never ran or failed —
    // requiring a successful inspection trapped the composer sheet behind disabled actions.
    let service = RelationshipServiceFake(scoreWrite: .transport)
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    #expect(model.createScoreChange(targetScore: 75, reason: "오프라인 점수"))
    await relationshipExpectEventually { model.scoreOutcomeRequiresConfirmation }

    #expect(model.abandonInconclusiveUnknownScoreOutcome())
    #expect(!model.scoreOutcomeRequiresConfirmation)
    #expect(model.notice?.contains("저장 여부를 확인하지 못한 채") == true)
    #expect(await service.scoreCreateCount == 1)
  }

  @Test
  func unknownCommentOutcomeCanBeAbandonedWithoutInspection() async {
    let service = RelationshipServiceFake(commentWrite: .transport)
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.threadState == .loaded }

    #expect(
      model.createComment(
        scoreChangeID: RelationshipFixtures.change.id,
        content: "오프라인 댓글"
      )
    )
    await relationshipExpectEventually { model.commentOutcomeRequiresConfirmation }

    #expect(
      model.abandonInconclusiveUnknownCommentOutcome(
        scoreChangeID: RelationshipFixtures.change.id
      )
    )
    #expect(!model.commentOutcomeRequiresConfirmation)
    #expect(await service.commentCreateCount == 1)
  }

  @Test
  func inconsistentCommentSnapshotCannotBeRetriedAndCanOnlyBeAbandoned() async {
    let service = RelationshipServiceFake(
      commentWrite: .transport,
      commentOutcomeRead: .intervening
    )
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.threadState == .loaded }

    #expect(
      model.createComment(
        scoreChangeID: RelationshipFixtures.change.id,
        content: "새 댓글"
      )
    )
    await relationshipExpectEventually { model.commentOutcomeRequiresConfirmation }
    model.inspectUnknownCommentOutcome(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.commentOutcomeInspectionState == .loaded }

    #expect(model.commentOutcomeInspectionResult == .inconclusive)
    #expect(!model.canRetryUnknownCommentOutcome(for: RelationshipFixtures.change.id))
    #expect(
      !model.resolveUnknownCommentOutcomeAsCommitted(
        scoreChangeID: RelationshipFixtures.change.id
      )
    )
    #expect(
      model.abandonInconclusiveUnknownCommentOutcome(
        scoreChangeID: RelationshipFixtures.change.id
      )
    )
    #expect(await service.commentCreateCount == 1)
  }

  @Test
  func normalReloadSupersedingScoreInspectionLeavesRecoveryRetryable() async {
    let service = RelationshipInspectionSupersedeService(delayedRead: .score)
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    model.createScoreChange(targetScore: 75, reason: "결과 불명")
    await relationshipExpectEventually { model.scoreOutcomeRequiresConfirmation }
    model.inspectUnknownScoreOutcome()
    await relationshipExpectEventually {
      await service.scoreLoadCount == 2 && model.scoreOutcomeInspectionState == .loading
    }

    model.reload(preservingVisibleContent: true)
    await relationshipExpectEventually {
      await service.scoreLoadCount == 3 && model.loadState == .loaded
    }

    #expect(model.scoreOutcomeInspectionState == .failed)
    #expect(!model.confirmUnknownScoreOutcomeForRetry())

    model.inspectUnknownScoreOutcome()
    await relationshipExpectEventually { model.scoreOutcomeInspectionState == .loaded }
    #expect(model.confirmUnknownScoreOutcomeForRetry())
  }

  @Test
  func normalThreadReloadSupersedingCommentInspectionLeavesRecoveryRetryable() async {
    let service = RelationshipInspectionSupersedeService(delayedRead: .comment)
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.threadState == .loaded }

    model.createComment(scoreChangeID: RelationshipFixtures.change.id, content: "결과 불명")
    await relationshipExpectEventually { model.commentOutcomeRequiresConfirmation }
    model.inspectUnknownCommentOutcome(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually {
      await service.threadLoadCount == 2 && model.commentOutcomeInspectionState == .loading
    }

    model.loadThread(
      scoreChangeID: RelationshipFixtures.change.id,
      preservingVisibleContent: true
    )
    await relationshipExpectEventually {
      await service.threadLoadCount == 3 && model.threadState == .loaded
    }

    #expect(model.commentOutcomeInspectionState == .failed)
    #expect(
      !model.resolveUnknownCommentOutcomeAsCommitted(
        scoreChangeID: RelationshipFixtures.change.id
      )
    )

    model.inspectUnknownCommentOutcome(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.commentOutcomeInspectionState == .loaded }
    #expect(
      model.confirmUnknownCommentOutcomeForRetry(
        scoreChangeID: RelationshipFixtures.change.id
      )
    )
  }

  @Test
  func unauthorizedReadClearsFeatureCacheAndRequestsPIN() async {
    let service = RelationshipServiceFake(read: .credentialRejected)
    let model = RelationshipModel(service: service)

    model.loadIfNeeded()
    await relationshipExpectEventually { model.authenticationRequired }

    #expect(model.scores == nil)
    #expect(model.changes.isEmpty)
    #expect(model.selectedThread == nil)
    #expect(await service.historyLoadCount == 0)
  }

  @Test
  func clearDropsAllRelationshipCacheForLocalSignOut() async {
    let service = RelationshipServiceFake()
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.threadState == .loaded }

    model.clear()

    #expect(model.loadState == .idle)
    #expect(model.threadState == .idle)
    #expect(model.scores == nil)
    #expect(model.changes.isEmpty)
    #expect(model.selectedThread == nil)
  }

  @Test
  func reloadDuringPaginationDoesNotLeaveNextPagePermanentlyBlocked() async {
    let service = ControlledPaginationService()
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    model.loadNextPage()
    await relationshipExpectEventually { await service.pageTwoRequestCount == 1 }
    #expect(model.pagingState == .loading)

    model.reload()
    await relationshipExpectEventually {
      let firstPageCount = await service.firstPageRequestCount
      return model.loadState == .loaded && firstPageCount == 2
    }
    #expect(model.pagingState == .idle)

    model.loadNextPage()
    await relationshipExpectEventually { await service.pageTwoRequestCount == 2 }
    await service.succeedPageTwo(request: 1)
    await relationshipExpectEventually { model.currentPage == 2 }
    #expect(model.pagingState == .idle)

    // Let the canceled, stale request finish last; its generation must not replace the new page.
    await service.succeedPageTwo(request: 0)
    await Task.yield()
    #expect(model.currentPage == 2)
    #expect(model.changes.map(\.id) == [101, 102])
  }

  @Test
  func failedPaginationExposesRetryStateAndClearsItAfterSuccess() async {
    let service = ControlledPaginationService()
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    model.loadNextPage()
    await relationshipExpectEventually { await service.pageTwoRequestCount == 1 }
    await service.failPageTwo(request: 0)
    await relationshipExpectEventually { model.pagingState == .failed }

    #expect(model.archiveNotice == "다음 기록을 불러오지 못했어요. 다시 시도해 주세요.")
    #expect(model.notice == nil)

    model.loadNextPage()
    await relationshipExpectEventually { await service.pageTwoRequestCount == 2 }
    #expect(model.pagingState == .loading)
    #expect(model.archiveNotice == nil)
    await service.succeedPageTwo(request: 1)
    await relationshipExpectEventually { model.currentPage == 2 }

    #expect(model.pagingState == .idle)
    #expect(model.archiveNotice == nil)
    #expect(model.notice == nil)
  }

  // Regression: with offset pagination, a list that grew at the front makes the next page
  // overlap already-loaded changes. That overlap used to be treated as schema drift, which
  // made "이전 기록 더 불러오기" fail forever after one new score change.
  @Test
  func nextPageAbsorbsOffsetOverlapInsteadOfFailingForever() async {
    let service = OverlappingPaginationService()
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    model.loadNextPage()
    await relationshipExpectEventually { model.currentPage == 2 }

    #expect(model.changes.map(\.id) == [101, 102])
    #expect(model.archiveNotice == nil)
    #expect(model.pagingState == .idle)
    #expect(model.hasNextPage == false)
  }

  @Test
  func screenExitInvalidatesThreadReadAndIgnoresItsLateCompletion() async {
    let service = ControlledThreadReadService()
    let model = RelationshipModel(service: service)

    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { await service.threadRequestCount == 1 }
    #expect(model.threadState == .loading)

    model.cancelThreadReadForScreenExit(scoreChangeID: RelationshipFixtures.change.id)

    #expect(model.threadState == .idle)
    #expect(model.selectedThread == nil)

    await service.succeedThreadRead()
    await relationshipExpectEventually { await service.threadReturnCount == 1 }
    try? await Task.sleep(for: .milliseconds(30))

    #expect(model.threadState == .idle)
    #expect(model.selectedThread == nil)
  }

  @Test
  func exitingPreviousThreadDoesNotCancelReplacementRead() async {
    let service = ControlledThreadReadService()
    let model = RelationshipModel(service: service)

    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { await service.threadRequestCount == 1 }

    model.loadThread(scoreChangeID: RelationshipFixtures.createdChange.id)
    await relationshipExpectEventually { await service.threadRequestCount == 2 }

    model.cancelThreadReadForScreenExit(scoreChangeID: RelationshipFixtures.change.id)
    #expect(model.threadState == .loading)
    #expect(model.selectedThreadScoreChangeID == RelationshipFixtures.createdChange.id)

    await service.succeedThreadRead(
      scoreChangeID: RelationshipFixtures.createdChange.id,
      with: RelationshipFixtures.secondThread
    )
    await relationshipExpectEventually {
      model.threadState == .loaded
        && model.selectedThread?.change.id == RelationshipFixtures.createdChange.id
    }

    await service.succeedThreadRead(
      scoreChangeID: RelationshipFixtures.change.id,
      with: RelationshipFixtures.thread
    )
    await relationshipExpectEventually { await service.threadReturnCount == 2 }
    try? await Task.sleep(for: .milliseconds(30))

    #expect(model.threadState == .loaded)
    #expect(model.selectedThread == RelationshipFixtures.secondThread)
  }

  @Test
  func delayedExitFromSameThreadDoesNotCancelReopenedScreen() async {
    let service = ControlledThreadReadService()
    let model = RelationshipModel(service: service)
    let changeID = RelationshipFixtures.change.id
    let oldScreen = UUID()
    let newScreen = UUID()
    model.openThreadScreen(scoreChangeID: changeID, screenID: oldScreen)
    await relationshipExpectEventually { await service.threadRequestCount == 1 }
    await service.succeedThreadRead()
    await relationshipExpectEventually { model.threadState == .loaded }

    model.openThreadScreen(scoreChangeID: changeID, screenID: newScreen)
    await relationshipExpectEventually { await service.threadRequestCount == 2 }
    model.cancelThreadReadForScreenExit(scoreChangeID: changeID, screenID: oldScreen)
    #expect(model.threadState == .loading)
    await service.succeedThreadRead()
    await relationshipExpectEventually { model.threadState == .loaded }
    #expect(model.selectedThread == RelationshipFixtures.thread)

    model.cancelThreadReadForScreenExit(scoreChangeID: changeID, screenID: newScreen)
    #expect(model.threadState == .idle)
  }

  @Test
  func navigatingToAnotherThreadSettlesIssuedCommentWriteWithoutMutatingSelection() async {
    let service = ControlledCommentWriteService()
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.threadState == .loaded }

    model.createComment(scoreChangeID: RelationshipFixtures.change.id, content: "새 댓글")
    await relationshipExpectEventually { await service.commentRequestCount == 1 }
    #expect(model.commentSubmissionState == .submitting)

    model.cancelThreadReadForScreenExit(scoreChangeID: RelationshipFixtures.change.id)
    #expect(model.threadState == .idle)
    #expect(model.selectedThread == nil)
    model.loadThread(scoreChangeID: RelationshipFixtures.createdChange.id)
    await relationshipExpectEventually {
      model.selectedThread?.change.id == RelationshipFixtures.createdChange.id
    }
    #expect(model.commentSubmissionState == .submitting)
    #expect(
      model.commentSubmissionState(for: RelationshipFixtures.createdChange.id) == .idle
    )
    #expect(model.commentNotice(for: RelationshipFixtures.createdChange.id) == nil)

    await service.succeedCommentWrite()
    await relationshipExpectEventually { model.commentSubmissionState == .idle }
    try? await Task.sleep(for: .milliseconds(30))

    #expect(await service.commentRequestCount == 1)
    #expect(model.selectedThread == RelationshipFixtures.secondThread)
    #expect(
      model.changes.first(where: { $0.id == RelationshipFixtures.change.id })?.commentCount == 2
    )
    #expect(
      model.changes.first(where: { $0.id == RelationshipFixtures.createdChange.id })?.commentCount
        == 0
    )
    #expect(model.lastSuccessfulCommentScoreChangeID == RelationshipFixtures.change.id)
    #expect(model.toast == "댓글을 남겼어요.")
    #expect(model.commentNotice(for: RelationshipFixtures.change.id) == nil)
    #expect(model.commentNotice(for: RelationshipFixtures.createdChange.id) == nil)
  }

  @Test
  func ambiguousCommentOutcomeAfterNavigationSettlesWithoutRetryOrNewThreadMutation() async {
    let service = ControlledCommentWriteService()
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.threadState == .loaded }

    model.createComment(scoreChangeID: RelationshipFixtures.change.id, content: "새 댓글")
    await relationshipExpectEventually { await service.commentRequestCount == 1 }
    model.cancelThreadReadForScreenExit(scoreChangeID: RelationshipFixtures.change.id)
    model.loadThread(scoreChangeID: RelationshipFixtures.createdChange.id)
    await relationshipExpectEventually {
      model.selectedThread?.change.id == RelationshipFixtures.createdChange.id
    }

    await service.failCommentWrite()
    await relationshipExpectEventually { model.commentSubmissionState == .failed }
    try? await Task.sleep(for: .milliseconds(30))

    #expect(await service.commentRequestCount == 1)
    #expect(model.selectedThread == RelationshipFixtures.secondThread)
    #expect(
      model.changes.first(where: { $0.id == RelationshipFixtures.change.id })?.commentCount == 1
    )
    #expect(model.lastSuccessfulCommentScoreChangeID == nil)
    #expect(model.commentOutcomeRequiresConfirmation)
    #expect(model.commentOutcomeScoreChangeID == RelationshipFixtures.change.id)
    #expect(
      !model.createComment(
        scoreChangeID: RelationshipFixtures.createdChange.id,
        content: "다른 대화의 중복 위험 댓글"
      )
    )
    #expect(
      model.commentNotice(for: RelationshipFixtures.change.id)?
        .contains("재전송을 잠갔어요") == true
    )
    #expect(model.commentNotice(for: RelationshipFixtures.createdChange.id) == nil)

    model.inspectUnknownCommentOutcome(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually {
      model.commentOutcomeInspectionState == .loaded
        && model.selectedThread?.change.id == RelationshipFixtures.change.id
    }
    #expect(
      model.confirmUnknownCommentOutcomeForRetry(
        scoreChangeID: RelationshipFixtures.change.id
      )
    )
    #expect(!model.commentOutcomeRequiresConfirmation)
  }

  @Test
  func committedCommentIsMergedIntoLateStaleReadOfSameThread() async {
    let service = ControlledCommentWriteService()
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.threadState == .loaded }

    model.createComment(scoreChangeID: RelationshipFixtures.change.id, content: "새 댓글")
    await relationshipExpectEventually { await service.commentRequestCount == 1 }

    model.cancelThreadReadForScreenExit(scoreChangeID: RelationshipFixtures.change.id)
    await service.delayNextThreadRead(scoreChangeID: RelationshipFixtures.change.id)
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { await service.hasDelayedThreadRead }

    await service.succeedCommentWrite()
    await relationshipExpectEventually { model.commentSubmissionState == .idle }
    #expect(model.threadState == .loading)

    await service.succeedDelayedThreadRead(with: RelationshipFixtures.thread)
    await relationshipExpectEventually { model.threadState == .loaded }

    #expect(model.selectedThread?.change.commentCount == 2)
    #expect(model.selectedThread?.comments.map(\.id) == [301, 302])
    #expect(model.toast == "댓글을 남겼어요.")
    #expect(model.commentNotice(for: RelationshipFixtures.change.id) == nil)
    #expect(await service.commentRequestCount == 1)
  }

  @Test
  func mixedThreadSnapshotDoesNotDoubleCountAcknowledgedComment() async {
    let service = ControlledCommentWriteService()
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.threadState == .loaded }

    model.createComment(scoreChangeID: RelationshipFixtures.change.id, content: "새 댓글")
    await relationshipExpectEventually { await service.commentRequestCount == 1 }
    await service.succeedCommentWrite()
    await relationshipExpectEventually { model.commentSubmissionState == .idle }

    model.cancelThreadReadForScreenExit(scoreChangeID: RelationshipFixtures.change.id)
    await service.delayNextThreadRead(scoreChangeID: RelationshipFixtures.change.id)
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { await service.hasDelayedThreadRead }
    await service.succeedDelayedThreadRead(with: RelationshipFixtures.mixedCaughtUpThread)
    await relationshipExpectEventually { model.threadState == .loaded }

    #expect(model.selectedThread?.change.commentCount == 2)
    #expect(model.selectedThread?.comments.map(\.id) == [301, 302])
    #expect(await service.commentRequestCount == 1)
  }

  @Test
  func reloadStartedBeforeCommentSuccessPreservesCountWhenStaleHistoryFinishesLast() async {
    let service = ControlledCommentWriteService()
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    model.createComment(scoreChangeID: RelationshipFixtures.change.id, content: "새 댓글")
    await relationshipExpectEventually { await service.commentRequestCount == 1 }
    await service.delayNextHistoryRead()
    model.reload()
    await relationshipExpectEventually { await service.hasDelayedHistoryRead }

    await service.succeedCommentWrite()
    await relationshipExpectEventually { model.commentSubmissionState == .idle }
    #expect(
      model.changes.first(where: { $0.id == RelationshipFixtures.change.id })?.commentCount == 2
    )

    await service.succeedDelayedHistoryRead(with: RelationshipFixtures.pageWithSecondChange)
    await relationshipExpectEventually { model.loadState == .loaded }

    #expect(await service.commentRequestCount == 1)
    #expect(
      model.changes.first(where: { $0.id == RelationshipFixtures.change.id })?.commentCount == 2
    )
    #expect(model.toast == "댓글을 남겼어요.")
    #expect(model.commentNotice(for: RelationshipFixtures.change.id) == nil)
  }

  @Test
  func reloadStartedAfterCommentSuccessPreservesStaleCountWithoutDuplicatingCaughtUpCount() async {
    let service = ControlledCommentWriteService()
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    model.createComment(scoreChangeID: RelationshipFixtures.change.id, content: "새 댓글")
    await relationshipExpectEventually { await service.commentRequestCount == 1 }
    await service.succeedCommentWrite()
    await relationshipExpectEventually { model.commentSubmissionState == .idle }

    await service.delayNextHistoryRead()
    model.reload()
    await relationshipExpectEventually { await service.hasDelayedHistoryRead }
    await service.succeedDelayedHistoryRead(with: RelationshipFixtures.pageWithSecondChange)
    await relationshipExpectEventually { model.loadState == .loaded }
    #expect(
      model.changes.first(where: { $0.id == RelationshipFixtures.change.id })?.commentCount == 2
    )

    await service.delayNextHistoryRead()
    model.reload()
    await relationshipExpectEventually { await service.hasDelayedHistoryRead }
    await service.succeedDelayedHistoryRead(with: RelationshipFixtures.caughtUpPage)
    await relationshipExpectEventually { model.loadState == .loaded }

    #expect(await service.commentRequestCount == 1)
    #expect(
      model.changes.first(where: { $0.id == RelationshipFixtures.change.id })?.commentCount == 2
    )
  }

  @Test
  func ambiguousCommentOutcomeRemainsVisibleWhenReloadChangesDataGeneration() async {
    let service = ControlledCommentWriteService()
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    model.createComment(scoreChangeID: RelationshipFixtures.change.id, content: "새 댓글")
    await relationshipExpectEventually { await service.commentRequestCount == 1 }
    await service.delayNextHistoryRead()
    model.reload()
    await relationshipExpectEventually { await service.hasDelayedHistoryRead }

    await service.failCommentWrite()
    await relationshipExpectEventually { model.commentSubmissionState == .failed }
    await service.succeedDelayedHistoryRead(with: RelationshipFixtures.pageWithSecondChange)
    await relationshipExpectEventually { model.loadState == .loaded }

    #expect(await service.commentRequestCount == 1)
    #expect(model.commentOutcomeRequiresConfirmation)
    #expect(
      model.commentNotice(for: RelationshipFixtures.change.id)?
        .contains("재전송을 잠갔어요") == true
    )
  }

  @Test
  func commentConflictRemainsActionableWhenReloadChangesDataGeneration() async {
    let service = ControlledCommentWriteService()
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }

    model.createComment(scoreChangeID: RelationshipFixtures.change.id, content: "새 댓글")
    await relationshipExpectEventually { await service.commentRequestCount == 1 }
    await service.delayNextHistoryRead()
    model.reload()
    await relationshipExpectEventually { await service.hasDelayedHistoryRead }

    await service.conflictCommentWrite()
    await relationshipExpectEventually {
      model.conflict == .comment(scoreChangeID: RelationshipFixtures.change.id)
    }
    await service.succeedDelayedHistoryRead(with: RelationshipFixtures.pageWithSecondChange)
    await relationshipExpectEventually { model.loadState == .loaded }

    #expect(await service.commentRequestCount == 1)
    #expect(model.commentSubmissionState == .idle)
    #expect(model.conflict == .comment(scoreChangeID: RelationshipFixtures.change.id))
  }

  @Test
  func cacheClearIgnoresLateCommentWriteCompletion() async {
    let service = ControlledCommentWriteService()
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.threadState == .loaded }
    model.createComment(scoreChangeID: RelationshipFixtures.change.id, content: "새 댓글")
    await relationshipExpectEventually { await service.commentRequestCount == 1 }

    model.clear()
    await service.succeedCommentWrite()
    try? await Task.sleep(for: .milliseconds(30))

    #expect(model.loadState == .idle)
    #expect(model.threadState == .idle)
    #expect(model.commentSubmissionState == .idle)
    #expect(model.commentSubmissionScoreChangeID == nil)
    #expect(model.scores == nil)
    #expect(model.changes.isEmpty)
    #expect(model.selectedThread == nil)
    #expect(model.commentNotice(for: RelationshipFixtures.change.id) == nil)
    #expect(await service.commentRequestCount == 1)
  }

  @Test
  func authenticationFailureIgnoresLateCommentWriteCompletion() async {
    let service = ControlledCommentWriteService()
    let model = RelationshipModel(service: service)
    model.loadIfNeeded()
    await relationshipExpectEventually { model.loadState == .loaded }
    model.loadThread(scoreChangeID: RelationshipFixtures.change.id)
    await relationshipExpectEventually { model.threadState == .loaded }
    model.createComment(scoreChangeID: RelationshipFixtures.change.id, content: "새 댓글")
    await relationshipExpectEventually { await service.commentRequestCount == 1 }

    model.cancelThreadReadForScreenExit(scoreChangeID: RelationshipFixtures.change.id)
    await service.rejectNextThreadRead(scoreChangeID: RelationshipFixtures.createdChange.id)
    model.loadThread(scoreChangeID: RelationshipFixtures.createdChange.id)
    await relationshipExpectEventually { model.authenticationRequired }
    await service.succeedCommentWrite()
    try? await Task.sleep(for: .milliseconds(30))

    #expect(model.loadState == .idle)
    #expect(model.threadState == .idle)
    #expect(model.commentSubmissionState == .idle)
    #expect(model.commentSubmissionScoreChangeID == nil)
    #expect(model.scores == nil)
    #expect(model.changes.isEmpty)
    #expect(model.selectedThread == nil)
    #expect(model.commentNotice(for: RelationshipFixtures.change.id) == nil)
    #expect(await service.commentRequestCount == 1)
  }

  @Test
  func submissionAccessibilityDescribesIdleFailureAndProgressStates() {
    #expect(
      RelationshipSubmissionAccessibility.score(
        state: .idle,
        targetScore: 75,
        canSubmit: true
      )
        == RelationshipSubmissionAccessibility(
          label: "점수 기록하기",
          value: "선택한 점수 75점"
        )
    )
    #expect(
      RelationshipSubmissionAccessibility.score(
        state: .submitting,
        targetScore: 75,
        canSubmit: false
      ) == RelationshipSubmissionAccessibility(label: "점수 저장 중", value: "진행 중")
    )
    #expect(
      RelationshipSubmissionAccessibility.comment(
        state: .failed,
        hasContent: true,
        isBlockedByAnotherSubmission: false
      )
        == RelationshipSubmissionAccessibility(
          label: "댓글 남기기",
          value: "이전 저장 실패, 입력한 댓글 저장 가능"
        )
    )
    #expect(
      RelationshipSubmissionAccessibility.comment(
        state: .idle,
        hasContent: true,
        isBlockedByAnotherSubmission: false
      )
        == RelationshipSubmissionAccessibility(
          label: "댓글 남기기",
          value: "입력한 댓글 저장 가능"
        )
    )
    #expect(
      RelationshipSubmissionAccessibility.comment(
        state: .submitting,
        hasContent: true
      ) == RelationshipSubmissionAccessibility(label: "댓글 저장 중", value: "진행 중")
    )
    #expect(
      RelationshipSubmissionAccessibility.comment(
        state: .idle,
        hasContent: true,
        isBlockedByAnotherSubmission: true
      )
        == RelationshipSubmissionAccessibility(
          label: "댓글 남기기",
          value: "다른 댓글 저장이 끝날 때까지 기다려 주세요"
        )
    )
  }

  @Test
  func threadCommentDraftsAreKeptPerScoreChangeSoLeavingTheThreadNeedsNoExitLock() {
    let model = RelationshipModel(service: RelationshipServiceFake())

    model.updateCommentDraft(scoreChangeID: 11, content: "쓰다 만 답장")
    #expect(model.commentDraft(scoreChangeID: 11) == "쓰다 만 답장")
    // Scoped per thread: another score change must not inherit this draft.
    #expect(model.commentDraft(scoreChangeID: 12) == "")

    // Emptying the field drops the entry instead of leaving a blank draft behind.
    model.updateCommentDraft(scoreChangeID: 11, content: "")
    #expect(model.commentDrafts.isEmpty)

    model.updateCommentDraft(scoreChangeID: 11, content: "다시 쓴 답장")
    model.discardCommentDraft(scoreChangeID: 11)
    #expect(model.commentDraft(scoreChangeID: 11) == "")
  }

  @Test
  func endingTheSessionDropsEveryThreadCommentDraft() {
    let model = RelationshipModel(service: RelationshipServiceFake())

    model.updateCommentDraft(scoreChangeID: 11, content: "남은 초안")
    model.updateCommentDraft(scoreChangeID: 12, content: "다른 초안")
    model.clear()

    #expect(model.commentDrafts.isEmpty)
  }
}

private actor RelationshipServiceFake: RelationshipServing {
  enum Read: Sendable { case credentialRejected, success }
  enum Write: Sendable { case cancellation, conflict, success, transport }
  enum OutcomeRead: Sendable { case committed, intervening, original }

  private let read: Read
  private let scoreWrite: Write
  private let commentWrite: Write
  private let scoreOutcomeRead: OutcomeRead
  private let commentOutcomeRead: OutcomeRead
  private(set) var scoreLoadCount = 0
  private(set) var historyLoadCount = 0
  private(set) var scoreCreateCount = 0
  private(set) var threadLoadCount = 0
  private(set) var commentCreateCount = 0

  init(
    read: Read = .success,
    scoreWrite: Write = .success,
    commentWrite: Write = .success,
    scoreOutcomeRead: OutcomeRead = .original,
    commentOutcomeRead: OutcomeRead = .original
  ) {
    self.read = read
    self.scoreWrite = scoreWrite
    self.commentWrite = commentWrite
    self.scoreOutcomeRead = scoreOutcomeRead
    self.commentOutcomeRead = commentOutcomeRead
  }

  func loadRelationshipScores() async throws -> RelationshipScores {
    scoreLoadCount += 1
    if read == .credentialRejected { throw WoorisaiAPIError.credentialRejected }
    if scoreLoadCount > 1 {
      switch scoreOutcomeRead {
      case .committed: return RelationshipFixtures.createdScores
      case .intervening: return RelationshipFixtures.interveningScores
      case .original: break
      }
    }
    return RelationshipFixtures.scores
  }

  func loadScoreChanges(pageNumber: Int) async throws -> RelationshipScoreChangePage {
    historyLoadCount += 1
    if historyLoadCount > 1 {
      switch scoreOutcomeRead {
      case .committed: return RelationshipFixtures.pageWithSecondChange
      case .intervening: return RelationshipFixtures.pageWithInterveningChange
      case .original: break
      }
    }
    return RelationshipFixtures.page
  }

  func createScoreChange(
    _ draft: RelationshipScoreChangeDraft
  ) async throws -> RelationshipScoreChangeCreated {
    scoreCreateCount += 1
    switch scoreWrite {
    case .cancellation: throw CancellationError()
    case .conflict: throw WoorisaiAPIError.conflict
    case .transport: throw WoorisaiAPIError.transport
    case .success: return RelationshipFixtures.created
    }
  }

  func loadScoreChange(id: Int64) async throws -> RelationshipScoreThread {
    threadLoadCount += 1
    if threadLoadCount > 1 {
      switch commentOutcomeRead {
      case .committed: return RelationshipFixtures.threadWithCreatedComment
      case .intervening: return RelationshipFixtures.inconclusiveThread
      case .original: break
      }
    }
    return RelationshipFixtures.thread
  }

  func createScoreChangeComment(
    scoreChangeID: Int64,
    draft: RelationshipScoreCommentDraft
  ) async throws -> RelationshipScoreComment {
    commentCreateCount += 1
    switch commentWrite {
    case .cancellation: throw CancellationError()
    case .conflict: throw WoorisaiAPIError.conflict
    case .transport: throw WoorisaiAPIError.transport
    case .success: return RelationshipFixtures.createdComment
    }
  }
}

private actor RelationshipInspectionSupersedeService: RelationshipServing {
  enum DelayedRead: Equatable, Sendable {
    case score
    case comment
  }

  private let delayedRead: DelayedRead
  private(set) var scoreLoadCount = 0
  private(set) var threadLoadCount = 0

  init(delayedRead: DelayedRead) {
    self.delayedRead = delayedRead
  }

  func loadRelationshipScores() async throws -> RelationshipScores {
    scoreLoadCount += 1
    if delayedRead == .score, scoreLoadCount == 2 {
      try await Task.sleep(for: .seconds(60))
    }
    return RelationshipFixtures.scores
  }

  func loadScoreChanges(pageNumber: Int) -> RelationshipScoreChangePage {
    RelationshipFixtures.page
  }

  func createScoreChange(
    _ draft: RelationshipScoreChangeDraft
  ) throws -> RelationshipScoreChangeCreated {
    throw WoorisaiAPIError.transport
  }

  func loadScoreChange(id: Int64) async throws -> RelationshipScoreThread {
    threadLoadCount += 1
    if delayedRead == .comment, threadLoadCount == 2 {
      try await Task.sleep(for: .seconds(60))
    }
    return RelationshipFixtures.thread
  }

  func createScoreChangeComment(
    scoreChangeID: Int64,
    draft: RelationshipScoreCommentDraft
  ) throws -> RelationshipScoreComment {
    throw WoorisaiAPIError.transport
  }
}

private actor OverlappingPaginationService: RelationshipServing {
  func loadRelationshipScores() async throws -> RelationshipScores {
    RelationshipFixtures.scores
  }

  func loadScoreChanges(pageNumber: Int) async throws -> RelationshipScoreChangePage {
    pageNumber == 1
      ? RelationshipScoreChangePage(
        changes: [RelationshipFixtures.change], pageNumber: 1, hasNext: true, totalCount: 2
      )
      : RelationshipScoreChangePage(
        changes: [RelationshipFixtures.change, RelationshipFixtures.createdChange],
        pageNumber: 2,
        hasNext: false,
        totalCount: 2
      )
  }

  func createScoreChange(
    _ draft: RelationshipScoreChangeDraft
  ) async throws -> RelationshipScoreChangeCreated {
    throw RelationshipModelTestFailure.unexpectedOperation
  }

  func loadScoreChange(id: Int64) async throws -> RelationshipScoreThread {
    throw RelationshipModelTestFailure.unexpectedOperation
  }

  func createScoreChangeComment(
    scoreChangeID: Int64,
    draft: RelationshipScoreCommentDraft
  ) async throws -> RelationshipScoreComment {
    throw RelationshipModelTestFailure.unexpectedOperation
  }
}

private actor ControlledPaginationService: RelationshipServing {
  private var pageTwoContinuations:
    [Int: CheckedContinuation<RelationshipScoreChangePage, any Error>] = [:]
  private(set) var firstPageRequestCount = 0
  private(set) var pageTwoRequestCount = 0

  func loadRelationshipScores() async throws -> RelationshipScores {
    RelationshipFixtures.scores
  }

  func loadScoreChanges(pageNumber: Int) async throws -> RelationshipScoreChangePage {
    if pageNumber == 1 {
      firstPageRequestCount += 1
      return RelationshipScoreChangePage(
        changes: [RelationshipFixtures.change],
        pageNumber: 1,
        hasNext: true,
        totalCount: 2
      )
    }

    let request = pageTwoRequestCount
    pageTwoRequestCount += 1
    return try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { continuation in
        pageTwoContinuations[request] = continuation
      }
    } onCancel: {
      // Deliberately finish after reload to exercise stale page cleanup.
    }
  }

  func succeedPageTwo(request: Int) {
    pageTwoContinuations.removeValue(forKey: request)?.resume(
      returning: RelationshipScoreChangePage(
        changes: [RelationshipFixtures.createdChange],
        pageNumber: 2,
        hasNext: false,
        totalCount: 2
      )
    )
  }

  func failPageTwo(request: Int) {
    pageTwoContinuations.removeValue(forKey: request)?.resume(
      throwing: WoorisaiAPIError.serviceUnavailable
    )
  }

  func createScoreChange(
    _ draft: RelationshipScoreChangeDraft
  ) async throws -> RelationshipScoreChangeCreated {
    throw RelationshipModelTestFailure.unexpectedOperation
  }

  func loadScoreChange(id: Int64) async throws -> RelationshipScoreThread {
    throw RelationshipModelTestFailure.unexpectedOperation
  }

  func createScoreChangeComment(
    scoreChangeID: Int64,
    draft: RelationshipScoreCommentDraft
  ) async throws -> RelationshipScoreComment {
    throw RelationshipModelTestFailure.unexpectedOperation
  }
}

private actor ControlledThreadReadService: RelationshipServing {
  private var continuations: [Int64: CheckedContinuation<RelationshipScoreThread, any Error>] = [:]
  private(set) var threadRequestCount = 0
  private(set) var threadReturnCount = 0

  func loadRelationshipScores() async throws -> RelationshipScores {
    throw RelationshipModelTestFailure.unexpectedOperation
  }

  func loadScoreChanges(pageNumber: Int) async throws -> RelationshipScoreChangePage {
    throw RelationshipModelTestFailure.unexpectedOperation
  }

  func createScoreChange(
    _ draft: RelationshipScoreChangeDraft
  ) async throws -> RelationshipScoreChangeCreated {
    throw RelationshipModelTestFailure.unexpectedOperation
  }

  func loadScoreChange(id: Int64) async throws -> RelationshipScoreThread {
    threadRequestCount += 1
    let thread = try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { continuation in
        continuations[id] = continuation
      }
    } onCancel: {
      // Deliberately complete after cancellation to verify the model ignores stale data.
    }
    threadReturnCount += 1
    return thread
  }

  func succeedThreadRead(
    scoreChangeID: Int64 = RelationshipFixtures.change.id,
    with thread: RelationshipScoreThread = RelationshipFixtures.thread
  ) {
    continuations.removeValue(forKey: scoreChangeID)?.resume(returning: thread)
  }

  func createScoreChangeComment(
    scoreChangeID: Int64,
    draft: RelationshipScoreCommentDraft
  ) async throws -> RelationshipScoreComment {
    throw RelationshipModelTestFailure.unexpectedOperation
  }
}

private actor ControlledCommentWriteService: RelationshipServing {
  private var continuation: CheckedContinuation<RelationshipScoreComment, any Error>?
  private var delayNextHistoryRequest = false
  private var delayedHistoryContinuation:
    CheckedContinuation<RelationshipScoreChangePage, any Error>?
  private var delayedThreadContinuation: CheckedContinuation<RelationshipScoreThread, any Error>?
  private var delayedThreadScoreChangeID: Int64?
  private var rejectedThreadScoreChangeID: Int64?
  private(set) var commentRequestCount = 0
  private(set) var threadRequestCount = 0

  func loadRelationshipScores() async throws -> RelationshipScores {
    RelationshipFixtures.scores
  }

  func loadScoreChanges(pageNumber: Int) async throws -> RelationshipScoreChangePage {
    if delayNextHistoryRequest {
      delayNextHistoryRequest = false
      return try await withCheckedThrowingContinuation { continuation in
        delayedHistoryContinuation = continuation
      }
    }
    return RelationshipFixtures.pageWithSecondChange
  }

  func delayNextHistoryRead() {
    delayNextHistoryRequest = true
  }

  var hasDelayedHistoryRead: Bool {
    delayedHistoryContinuation != nil
  }

  func succeedDelayedHistoryRead(with page: RelationshipScoreChangePage) {
    delayedHistoryContinuation?.resume(returning: page)
    delayedHistoryContinuation = nil
  }

  func createScoreChange(
    _ draft: RelationshipScoreChangeDraft
  ) async throws -> RelationshipScoreChangeCreated {
    throw RelationshipModelTestFailure.unexpectedOperation
  }

  func loadScoreChange(id: Int64) async throws -> RelationshipScoreThread {
    threadRequestCount += 1
    if rejectedThreadScoreChangeID == id {
      rejectedThreadScoreChangeID = nil
      throw WoorisaiAPIError.credentialRejected
    }
    if delayedThreadScoreChangeID == id {
      delayedThreadScoreChangeID = nil
      return try await withCheckedThrowingContinuation { continuation in
        delayedThreadContinuation = continuation
      }
    }

    switch id {
    case RelationshipFixtures.change.id:
      return RelationshipFixtures.thread
    case RelationshipFixtures.createdChange.id:
      return RelationshipFixtures.secondThread
    default:
      throw WoorisaiAPIError.notFound
    }
  }

  func delayNextThreadRead(scoreChangeID: Int64) {
    delayedThreadScoreChangeID = scoreChangeID
  }

  func rejectNextThreadRead(scoreChangeID: Int64) {
    rejectedThreadScoreChangeID = scoreChangeID
  }

  var hasDelayedThreadRead: Bool {
    delayedThreadContinuation != nil
  }

  func succeedDelayedThreadRead(with thread: RelationshipScoreThread) {
    delayedThreadContinuation?.resume(returning: thread)
    delayedThreadContinuation = nil
  }

  func createScoreChangeComment(
    scoreChangeID: Int64,
    draft: RelationshipScoreCommentDraft
  ) async throws -> RelationshipScoreComment {
    commentRequestCount += 1
    return try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { continuation in
        self.continuation = continuation
      }
    } onCancel: {
      // A screen exit must not cancel an already-issued non-idempotent write.
    }
  }

  func succeedCommentWrite() {
    continuation?.resume(returning: RelationshipFixtures.createdComment)
    continuation = nil
  }

  func failCommentWrite() {
    continuation?.resume(throwing: WoorisaiAPIError.transport)
    continuation = nil
  }

  func conflictCommentWrite() {
    continuation?.resume(throwing: WoorisaiAPIError.conflict)
    continuation = nil
  }
}

private enum RelationshipModelTestFailure: Error, Sendable {
  case unexpectedOperation
}

private enum RelationshipFixtures {
  static let timestamp = Date(timeIntervalSince1970: 1_700_000_000)
  static let current = RelationshipParticipant(
    slot: .one,
    displayName: "봄",
    isCurrentParticipant: true
  )
  static let partner = RelationshipParticipant(
    slot: .two,
    displayName: "여름",
    isCurrentParticipant: false
  )
  static let scores = RelationshipScores(
    currentParticipant: current,
    partner: partner,
    outgoingScore: 70,
    incomingScore: 82,
    outgoingUpdatedAt: timestamp,
    incomingUpdatedAt: timestamp.addingTimeInterval(1)
  )
  static let createdScores = RelationshipScores(
    currentParticipant: current,
    partner: partner,
    outgoingScore: 75,
    incomingScore: 82,
    outgoingUpdatedAt: timestamp.addingTimeInterval(2),
    incomingUpdatedAt: timestamp.addingTimeInterval(1)
  )
  static let interveningScores = RelationshipScores(
    currentParticipant: current,
    partner: partner,
    outgoingScore: 80,
    incomingScore: 82,
    outgoingUpdatedAt: timestamp.addingTimeInterval(4),
    incomingUpdatedAt: timestamp.addingTimeInterval(1)
  )
  static let change = RelationshipScoreChange(
    id: 101,
    sourceParticipant: current,
    targetParticipant: partner,
    changedBy: current,
    delta: 5,
    resultingScore: 70,
    reason: "고마운 하루",
    createdAt: timestamp,
    commentCount: 1,
    attachments: []
  )
  static let comment = RelationshipScoreComment(
    id: 301,
    author: partner,
    content: "나도 고마워",
    createdAt: timestamp.addingTimeInterval(1),
    attachments: []
  )
  static let page = RelationshipScoreChangePage(
    changes: [change],
    pageNumber: 1,
    hasNext: false,
    totalCount: 1
  )
  static let thread = RelationshipScoreThread(change: change, comments: [comment])
  static let createdChange = RelationshipScoreChange(
    id: 102,
    sourceParticipant: current,
    targetParticipant: partner,
    changedBy: current,
    delta: 5,
    resultingScore: 75,
    reason: "새 점수",
    createdAt: timestamp.addingTimeInterval(2),
    commentCount: 0,
    attachments: []
  )
  static let pageWithSecondChange = RelationshipScoreChangePage(
    changes: [change, createdChange],
    pageNumber: 1,
    hasNext: false,
    totalCount: 2
  )
  static let interveningChange = RelationshipScoreChange(
    id: 103,
    sourceParticipant: current,
    targetParticipant: partner,
    changedBy: current,
    delta: 10,
    resultingScore: 80,
    reason: "다른 기기 변경",
    createdAt: timestamp.addingTimeInterval(4),
    commentCount: 0,
    attachments: []
  )
  static let pageWithInterveningChange = RelationshipScoreChangePage(
    changes: [interveningChange, change],
    pageNumber: 1,
    hasNext: false,
    totalCount: 2
  )
  static let changeWithAcknowledgedComment = RelationshipScoreChange(
    id: change.id,
    sourceParticipant: change.sourceParticipant,
    targetParticipant: change.targetParticipant,
    changedBy: change.changedBy,
    delta: change.delta,
    resultingScore: change.resultingScore,
    reason: change.reason,
    createdAt: change.createdAt,
    commentCount: 2,
    attachments: change.attachments
  )
  static let caughtUpPage = RelationshipScoreChangePage(
    changes: [changeWithAcknowledgedComment, createdChange],
    pageNumber: 1,
    hasNext: false,
    totalCount: 2
  )
  static let mixedCaughtUpThread = RelationshipScoreThread(
    change: changeWithAcknowledgedComment,
    comments: [comment]
  )
  static let secondThread = RelationshipScoreThread(change: createdChange, comments: [])
  static let created = RelationshipScoreChangeCreated(
    change: createdChange,
    outgoingScore: 75,
    outgoingUpdatedAt: createdChange.createdAt
  )
  static let createdComment = RelationshipScoreComment(
    id: 302,
    author: current,
    content: "새 댓글",
    createdAt: timestamp.addingTimeInterval(3),
    attachments: []
  )
  static let threadWithCreatedComment = RelationshipScoreThread(
    change: changeWithAcknowledgedComment,
    comments: [comment, createdComment]
  )
  static let inconclusiveThread = RelationshipScoreThread(
    change: change,
    comments: []
  )
}

@MainActor
private func relationshipExpectEventually(
  _ condition: @escaping @MainActor () async -> Bool,
  sourceLocation: SourceLocation = #_sourceLocation
) async {
  for _ in 0..<200 {
    if await condition() { return }
    try? await Task.sleep(for: .milliseconds(5))
  }
  Issue.record("관계 상태가 제한 시간 안에 수렴하지 않았습니다.", sourceLocation: sourceLocation)
}
