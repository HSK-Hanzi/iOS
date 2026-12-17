//
//  SpeakingQuizUITests.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Running a speaking quiz end to end. A test has no voice, so each launch scripts what the app
/// hears in place of the microphone; the tests exercise the grading of what was heard, all the way
/// to the results seal, and the screen shown when recognition can't be readied.
@Suite(.terminatesApp)
final class SpeakingQuizUITests: ZiliUITestCase {
  @Test
  func `Words said right are graded correct to results`() async throws {
    try await launch(speech: .echo)
    let quiz = try await QuizPage.openSpeaking(self)
    try await quiz.start()

    try await sayEveryWord(in: quiz, gradedAs: AccessibilityID.verdictCorrect)

    try await quiz.expectResults("Saying every word right runs the deck out to its results.")
  }

  @Test
  func `Words said wrong are graded for review to results`() async throws {
    try await launch(speech: .mishear)
    let quiz = try await QuizPage.openSpeaking(self)
    try await quiz.start()

    try await sayEveryWord(in: quiz, gradedAs: AccessibilityID.verdictNeedsReview)

    try await quiz.expectResults("Saying every word wrong runs the deck out to its results.")
  }

  @Test
  func `Recognition that cannot be readied is retried`() async throws {
    try await launch(speech: .unavailableUntilRetried)
    let quiz = try await QuizPage.openSpeaking(self)
    try await tapStart()

    try await expect(
      AccessibilityID.speakingUnavailable,
      "Recognition that can't be readied says so."
    )
    try await tap(AccessibilityID.speakingRetry, "Try readying recognition again.")
    try await quiz.expectProgress(
      card: 1,
      of: 20,
      "A retry that readies recognition starts the quiz."
    )
  }

  /// Lets each word be heard as it appears — a round starts listening by itself — checking it
  /// earns the verdict `verdictID`, and moves on until the deck runs out.
  private func sayEveryWord(in quiz: QuizPage, gradedAs verdictID: String) async throws {
    for _ in 0..<60 {
      if quiz.results.exists { break }
      guard await quiz.nextButton.wait() else { break }

      try await expect(verdictID, "The word is graded as expected.")
      await tapNext()
    }
  }
}
