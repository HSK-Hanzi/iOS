//
//  MacQuizWindowUITests.swift
//  ZiliUITests
//

#if os(macOS)
  import Foundation
  import Testing
  import XCUIAutomation
  import XCUITestKit

  /// Each quiz window deals and judges its own deck. Two recognition quizzes running at once must
  /// advance independently — the whole reason a quiz is a window rather than a tab.
  @Suite(.terminatesApp)
  final class MacQuizWindowUITests: ZiliUITestCase {
    /// The default deck size, so a fresh quiz's progress reads "1 / 20".
    private static let deckSize = 20

    @Test
    func `Concurrent recognition quizzes advance independently`() async throws {
      let app = try await launch()

      try await startRecognitionQuiz(in: app)
      try await startRecognitionQuiz(in: app)

      try #require(
        progressLabels(in: app, reading: 1).count == 2,
        "Both quizzes start at card 1."
      )

      app.typeKey(.rightArrow, modifierFlags: .command)

      let advanced = app.staticTexts[progressText(for: 2)]
      let advancedInTime = await advanced.wait(timeout: 5)
      try #require(advancedInTime, "The frontmost quiz advances.")
      #expect(progressLabels(in: app, reading: 1).count == 1, "The other quiz does not.")
    }

    /// Opens a recognition quiz with ⌘N and starts it from its configuration sheet, leaving the
    /// new window frontmost and showing its first card. The Start click can be swallowed by the
    /// sheet-dismiss transition; re-clicking until one more first-card label appears recovers the
    /// dropped click without racing a click that has registered but not yet dealt.
    private func startRecognitionQuiz(in app: XCUIApplication) async throws {
      let dealtBefore = progressLabels(in: app, reading: 1).count
      app.typeKey("n", modifierFlags: .command)
      let start = app.buttons["Start Quiz"].firstMatch
      let sheetAppeared = await start.wait(timeout: ScaledTimeouts.slowElement)
      try #require(sheetAppeared, "The configuration sheet appears.")
      let dealt = await Retry.untilVerified(
        action: { if start.exists { start.forceTap() } },
        until: {
          await self.progressLabels(in: app, reading: 1).element(boundBy: dealtBefore).wait()
        }
      )
      try #require(dealt, "The quiz deals its first card.")
    }

    private func progressLabels(in app: XCUIApplication, reading card: Int) -> XCUIElementQuery {
      app.staticTexts.matching(identifier: progressText(for: card))
    }

    private func progressText(for card: Int) -> String {
      "\(card) / \(Self.deckSize)"
    }
  }
#endif
