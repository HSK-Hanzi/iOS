//
//  QuizPage.swift
//  ZiliUITests
//

import Foundation
import XCUIAutomation
import XCUITestKit

/// A quiz, from its configuration form through its running deck to the results seal. One page covers
/// every quiz kind — recognition (flashcards), drawing, listening, and speaking — and speaking
/// practice, because they share a configuration form and a running frame (progress pill, close,
/// results); the kind-specific controls (judge buttons, the draw button, the listening answer
/// field) hang off the same page.
struct QuizPage: Page {
  let test: ZiliUITestCase

  // MARK: - Running-frame elements

  /// The results seal shown once the deck runs out.
  var results: XCUIElement { el(AccessibilityID.quizResults) }

  /// The progress pill, reading "1 / 20" on a freshly dealt default deck.
  var progress: XCUIElement { el(AccessibilityID.quizProgress) }

  /// The number of cards in the dealt deck, read off the progress pill's "1 / 20". The pill's text
  /// is its label on iOS and visionOS but its value on macOS, so whichever carries it is read.
  var deckSize: Int? {
    let text = progress.label.isEmpty ? progress.value as? String ?? "" : progress.label
    return text.split(separator: "/").last.flatMap {
      Int($0.trimmingCharacters(in: .whitespaces))
    }
  }

  /// The recognition quiz's "I knew it" judge button.
  var correctButton: XCUIElement { el(AccessibilityID.quizCorrectButton) }

  /// The button that advances to the next card after a graded reveal.
  var nextButton: XCUIElement { el(AccessibilityID.quizNextButton) }

  /// The prompt-phase "Draw it!" button; tapping it begins a drawing round's writing phase.
  var drawButton: XCUIElement { el(AccessibilityID.drawingDrawButton) }

  /// The writing-phase button that skips the current character.
  var skipButton: XCUIElement { el(AccessibilityID.quizSkipButton) }

  /// The field a listening answer is typed into while the sentence plays.
  var answerField: XCUIElement { el(AccessibilityID.listeningAnswerField) }

  // MARK: - Opening a quiz

  /// Opens a recognition (flashcard) quiz onto its configuration form.
  @discardableResult
  static func openRecognition(_ test: ZiliUITestCase) async throws -> Self {
    try await test.openRecognitionQuizConfiguration()
    return Self(test: test)
  }

  /// Opens a drawing quiz onto its configuration form.
  @discardableResult
  static func openDrawing(_ test: ZiliUITestCase) async throws -> Self {
    try await test.openDrawingQuizConfiguration()
    return Self(test: test)
  }

  /// Opens a listening quiz onto its configuration form.
  @discardableResult
  static func openListening(_ test: ZiliUITestCase) async throws -> Self {
    try await test.openListeningQuizConfiguration()
    return Self(test: test)
  }

  /// Opens a speaking quiz onto its configuration form.
  @discardableResult
  static func openSpeaking(_ test: ZiliUITestCase) async throws -> Self {
    try await test.openSpeakingQuizConfiguration()
    return Self(test: test)
  }

  /// Opens speaking practice onto its configuration form.
  @discardableResult
  static func openSpeakingPractice(_ test: ZiliUITestCase) async throws -> Self {
    try await test.openSpeakingPracticeConfiguration()
    return Self(test: test)
  }

  // MARK: - Actions

  /// Starts the quiz from its configuration form and waits for the first card's progress pill.
  func start() async throws {
    try await test.startQuiz()
  }

  /// Asserts the quiz reached its results seal.
  @discardableResult
  func expectResults(_ message: String = "The quiz reaches its results.") async throws
    -> XCUIElement
  {
    try await test.expect(AccessibilityID.quizResults, message)
  }

  /// Ends the quiz in progress, leaving the cards undealt.
  func close() async throws {
    try await test.tap(AccessibilityID.quizCloseButton, "Close the quiz.")
  }

  /// Judges the recognition quiz's current card correct.
  func judgeCorrect() {
    correctButton.forceTap()
  }

  /// Types `answer` into the listening answer field.
  func typeAnswer(_ answer: String) async throws {
    try await test.type(answer, into: answerField)
  }

  /// Grades the typed listening answer, swapping in its reveal.
  func submitAnswer() async throws {
    try await test.tap(AccessibilityID.listeningSubmit, "Check the typed answer.")
  }

  /// Waits for the progress pill to read `card` of `deckSize`.
  func expectProgress(card: Int, of deckSize: Int, _ message: String) async throws {
    try await test.expectText(of: progress, beginningWith: "\(card) / \(deckSize)", message)
  }

  #if os(macOS)
    /// Turns the card over with the Space key.
    func flipByKeyboard() {
      test.app.typeKey(" ", modifierFlags: [])
    }

    /// Judges the card with an unmodified arrow key — the reach a hardware keyboard has without
    /// the Mac's Quiz menu.
    func judgeByKeyboard(_ key: XCUIKeyboardKey) {
      test.app.typeKey(key, modifierFlags: [])
    }

    /// Waits for the progress pill to reach `card`. Only the card is matched, not the deck size
    /// after it, so a changed default deck doesn't turn these into assertions about nothing.
    func expectProgress(card: Int, _ message: String) async throws {
      try await test.expectText(of: progress, beginningWith: "\(card) / ", message)
    }
  #endif
}
