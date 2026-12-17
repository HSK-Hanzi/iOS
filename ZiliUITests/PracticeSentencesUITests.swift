//
//  PracticeSentencesUITests.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Reaching sentences: a word's example opening that sentence's detail, the empty Missed set a
/// learner sees before they've missed anything, and the path VoiceOver takes through a sentence.
@Suite(.terminatesApp)
final class PracticeSentencesUITests: ZiliUITestCase {
  /// A word whose first example sentence holds a word of more than one character (什么).
  private static let exampledWord = "喝"
  private static let exampledWordLink = "zili://word/%E5%96%9D"

  #if os(visionOS)
    /// VoiceOver on visionOS starts at the tab bar, ten stops before the sentence.
    private static let walkStops = 26
  #else
    private static let walkStops = 16
  #endif

  @Test
  func `Word entry opens an example sentence`() async throws {
    try await launch()
    let entry = try await openExampledWord()

    // The entry lists the word's example sentences, and one opens to that sentence's detail.
    try await entry.openFirstExample()
  }

  @Test
  func `Missed sentences are empty without misses`() async throws {
    try await launch()
    let sentences = try await PracticeSentencesPage.open(self)

    // With nothing missed yet, the Missed set shows its empty state.
    try await sentences.openMissed()
    try await sentences.expectEmptyState()
  }

  /// The path VoiceOver takes through a sentence, which 1.2 rebuilt and nothing has guarded since.
  /// ``ChineseText`` hands the character that opens a word the whole word as its label and hides
  /// the rest, so a swipe moves by word rather than by glyph, and the reading and translation come
  /// after the Hanzi rather than interleaved with it.
  ///
  /// The voice each stop is spoken in is the other half of that work and is not assertable:
  /// ``XCUIVoiceOverService/Output`` carries the utterance and nothing else.
  ///
  /// iOS only. `enable()` fails on macOS with "Timed out while enabling VoiceOver" on a host that
  /// has never run VoiceOver — there is no `com.apple.VoiceOver4` preference domain until it has,
  /// and its first launch puts up the welcome dialog that a test cannot dismiss. Running VoiceOver
  /// by hand once (⌘F5) settles the host; a CI runner would need the same, so this stays off macOS
  /// rather than turning the suite red on a fresh machine.
  #if !os(macOS)
    @Test
    func `VoiceOver moves through a sentence by word`() async throws {
      try await launch()
      try await openExampledWord().openFirstExample()
      let sentences = PracticeSentencesPage(test: self)

      let utterances = try sentences.utterancesWalkingForward(stops: Self.walkStops)
      let firstWord = try #require(
        utterances.firstIndex { $0.beginsWithHanzi && !$0.isBackButton },
        "VoiceOver reaches the sentence's Hanzi."
      )
      let words = utterances[firstWord...].prefix(while: \.beginsWithHanzi)

      try #require(words.count > 1, "A sentence is more than one stop.")
      try #require(
        words.contains { $0.leadingHanziCount > 1 },
        "A multi-character word is one stop — its trailing cells fold into the one that opens it."
      )

      let afterTheHanzi = utterances[(firstWord + words.count)...]
      let splitAroundReading = afterTheHanzi.contains(where: \.beginsWithHanzi)
      try #require(
        !splitAroundReading,
        "The sentence's words are reached together, not split around its reading."
      )
      let followedByReading = afterTheHanzi.contains(where: \.beginsWithLatinLetter)
      #expect(
        followedByReading,
        "The reading and the translation follow the Hanzi."
      )
    }
  #endif
}

extension PracticeSentencesUITests {
  /// Opens the exampled word's entry: by its link on iOS and visionOS, where typing a search raises
  /// a keyboard that scrolls the exact result out of reach, and by searching on macOS, where the
  /// test runner can't open a link.
  fileprivate func openExampledWord() async throws -> WordEntryPage {
    #if os(macOS)
      let dictionary = await DictionaryPage.open(self)
      try await dictionary.search(Self.exampledWord)
      return try await dictionary.openResult(Self.exampledWord)
    #else
      try follow(link: Self.exampledWordLink)
      return WordEntryPage(test: self)
    #endif
  }
}

extension String {
  /// Whether this utterance opens with Hanzi, which marks it as one of the sentence's words rather
  /// than a control, its reading, or its translation.
  fileprivate var beginsWithHanzi: Bool { leadingHanziCount > 0 }

  /// How many Hanzi this utterance opens with. More than one means VoiceOver reached a whole word.
  fileprivate var leadingHanziCount: Int {
    prefix { character in
      character.unicodeScalars.allSatisfy { (0x4E00...0x9FFF).contains($0.value) }
    }
    .count
  }

  /// Whether this utterance is a back button, which is titled with the word the sentence was opened
  /// from and so opens with Hanzi without being one of the sentence's words.
  fileprivate var isBackButton: Bool { hasSuffix("Back button") }

  /// Whether this utterance opens with a Latin letter — a reading or a translation, not Hanzi.
  fileprivate var beginsWithLatinLetter: Bool {
    guard let first else { return false }
    return first.isLetter && first.isASCII
  }
}
