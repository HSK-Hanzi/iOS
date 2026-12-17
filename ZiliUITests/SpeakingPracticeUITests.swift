//
//  SpeakingPracticeUITests.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Practicing speaking end to end. Each word is said by the app and then heard back; a test has no
/// voice, so each launch scripts what the app hears in place of the microphone. The tests follow a
/// deck said right through to its end and round again, and a word said wrong through to trying it
/// again and moving on.
@Suite(.terminatesApp)
final class SpeakingPracticeUITests: ZiliUITestCase {
  @Test
  func `Words said back run the deck out and round again`() async throws {
    try await launch(speech: .echo)
    let practice = try await QuizPage.openSpeakingPractice(self)
    try await practice.start()
    let deckSize = try #require(practice.deckSize, "The progress pill reads the deck size.")

    try await sayEveryWord(in: practice, gradedAs: AccessibilityID.verdictCorrect)

    try await expect(AccessibilityID.practiceFinished, "Every word said runs the deck out.")
    try await tap(AccessibilityID.practiceAgain, "Practice the deck again.")
    try await practice.expectProgress(card: 1, of: deckSize, "Practice Again starts the deck over.")
  }

  @Test
  func `Word said wrong can be tried again and passed`() async throws {
    try await launch(speech: .mishear)
    let practice = try await QuizPage.openSpeakingPractice(self)
    try await practice.start()
    let deckSize = try #require(practice.deckSize, "The progress pill reads the deck size.")

    try await expect(
      AccessibilityID.verdictNeedsReview,
      "A word said wrong is graded for improvement."
    )
    try await expect(AccessibilityID.speakingHeard, "What was heard instead is shown.")

    try await tap(AccessibilityID.practiceTryAgain, "Say the word again.")
    try await expect(AccessibilityID.verdictNeedsReview, "The word is heard and graded again.")
    try await practice.expectProgress(card: 1, of: deckSize, "Trying again stays on the same word.")

    practice.nextButton.forceTap()
    try await practice.expectProgress(card: 2, of: deckSize, "Next moves on to the following word.")
  }

  /// Lets each word be said and heard — a turn listens by itself once the word has been spoken —
  /// checking it earns the verdict `verdictID`, and moves on until the deck runs out.
  private func sayEveryWord(in practice: QuizPage, gradedAs verdictID: String) async throws {
    let finished = el(AccessibilityID.practiceFinished)
    for _ in 0..<60 {
      if finished.exists { break }
      guard await practice.nextButton.wait() else { break }

      try await expect(verdictID, "The word is graded as expected.")
      await tapNext()
    }
  }
}
