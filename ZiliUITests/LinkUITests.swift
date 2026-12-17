//
//  LinkUITests.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Following the links the widgets and the Start Review control open the app with, from a launch
/// that is sitting somewhere else entirely.
@Suite(.terminatesApp)
final class LinkUITests: ZiliUITestCase {
  @Test
  func `Word link opens its entry`() async throws {
    try await launch()
    try follow(link: "zili://word/%E5%A5%BD")

    try await WordEntryPage(test: self).expectVisible()
  }

  @Test
  func `Review link deals the favorites`() async throws {
    try await launch(seed: [.favorites])
    try follow(link: "zili://review")

    // Three seeded favorites, where the form's own default would deal twenty HSK words.
    try await QuizPage(test: self).expectProgress(card: 1, of: 3, "The review deals the favorites.")
  }

  @Test
  func `Review link with nothing starred stops at the form`() async throws {
    try await launch()
    try follow(link: "zili://review")

    try await expect(AccessibilityID.quizStartButton, "The form, with nothing to deal.")
    #expect(!el(AccessibilityID.quizProgress).exists, "No quiz was dealt.")
  }
}
