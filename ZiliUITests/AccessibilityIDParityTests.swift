//
//  AccessibilityIDParityTests.swift
//  ZiliUITests
//

import Foundation
import Testing

/// Guards the vocabulary the app and its UI tests share by hand. ``AccessibilityID`` is mirrored in
/// two places — `Zili/Helpers/AccessibilityID.swift` (the app) and this target's copy — because a UI
/// test target can neither link nor `@testable import` the app, so a true cross-target comparison
/// isn't available. What is checkable here is that this target's roster stays internally sound: no
/// two identifiers collide (a copy-paste hazard that would make one screen's element resolve
/// another's), none is blank, and every one is namespaced. A duplicate rawValue is the most likely
/// way the hand-mirrored enums drift into a silently wrong test, and this catches it.
struct AccessibilityIDParityTests {
  @Test
  func `Fixed identifiers are unique and namespaced`() {
    let identifiers = AccessibilityID.all

    #expect(!identifiers.isEmpty, "The identifier roster is populated.")

    for identifier in identifiers {
      #expect(
        !identifier.trimmingCharacters(in: .whitespaces).isEmpty,
        "No identifier is blank."
      )
      #expect(
        identifier.contains("."),
        "'\(identifier)' is namespaced (e.g. 'dictionary.results')."
      )
    }

    #expect(
      Set(identifiers).count == identifiers.count,
      "Every accessibility identifier is unique; a duplicate would resolve the wrong element."
    )
  }

  @Test
  func `Parameterized identifiers are namespaced and distinct`() {
    let level = AccessibilityID.characterSetLevel("Level 1")
    let pair = AccessibilityID.tonePairCell(3, 4)

    #expect(level.hasPrefix("characterSet.level."), "A character-set tile keeps its prefix.")
    #expect(pair.hasPrefix("tonePair.cell."), "A tone-pair cell keeps its prefix.")
    #expect(level != pair, "The two parameterized families don't collide.")

    #expect(
      !(AccessibilityID.all.contains(level) || AccessibilityID.all.contains(pair)),
      "A parameterized identifier is distinct from every fixed one."
    )
  }
}
