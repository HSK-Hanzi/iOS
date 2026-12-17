//
//  ListeningQuizUITests.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Hearing sentences and typing them back, end to end: hear a sentence, type an answer, and have it
/// auto-graded. CJK entry is unreliable in the simulator, so every answer is a deliberately-wrong
/// latin "x", exercising the wrong-answer grading path — in a quiz from the first prompt all the way
/// to the results seal, and in practice back to the prompt to try again.
@Suite(.terminatesApp)
final class ListeningQuizUITests: ZiliUITestCase {
  @Test
  func `Wrong answers are graded to results`() async throws {
    try await launch()
    try await openListeningQuizConfiguration()
    try await startQuiz()

    // Each round has two identified moments: the answer field while listening, then a graded reveal
    // whose "Next" button advances. A round is submit → Next; looping that runs the deck out to its
    // results.
    for _ in 0..<60 {
      if el(AccessibilityID.quizResults).exists { break }

      let answerField = el(AccessibilityID.listeningAnswerField)
      guard await answerField.wait() else { break }

      // The field submits on Return, running the same grading the "Check" button does, and the
      // reveal that replaces it takes the keyboard with it. Tapping "Check" instead would mean
      // dismissing a keyboard this screen gives no way to dismiss: it hides its navigation bar and
      // does not scroll, so the swipe fallback swipes at nothing until its deadline expires.
      try await type("x\n", into: answerField)

      // Grading only swaps in the reveal; its Next button advances the deck.
      let next = el(AccessibilityID.quizNextButton)
      if await next.wait() { next.forceTap() }
    }

    try await expect(
      AccessibilityID.quizResults,
      "Grading every wrong answer runs the deck out to its results."
    )
  }

  @Test
  func `Practice offers another try at a sentence typed wrong`() async throws {
    try await launch()
    try await openListeningSentencesPracticeConfiguration()
    try await startQuiz()

    try await type(
      "x\n",
      into: try await expect(AccessibilityID.listeningAnswerField, "The answer field.")
    )
    try await tap(AccessibilityID.practiceTryAgain, "Try the sentence again.")

    try await expect(AccessibilityID.listeningAnswerField, "The sentence is asked for again.")
  }
}
