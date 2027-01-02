//
//  RetentionMessageDraftTests.swift
//  InAppPurchaseViewer
//

import Foundation
import IAPModel
import Observation
import SwiftUI
import Testing

@MainActor
struct RetentionMessageDraftTests {
    @Observable
    @MainActor
    fileprivate final class Editor {
        var draft = RetentionMessageDraft()
    }

    @Test
    func removingAnEmptyBulletLeavesItsFieldBindingsSafe() throws {
        @Bindable var editor = Editor()
        editor.draft.addBullet()
        let id = try #require(editor.draft.bullets.first?.id)
        let text = $editor.draft[bulletID: id].text
        let image = $editor.draft[bulletID: id].image

        editor.draft.removeBullet(id: id)

        #expect(text.wrappedValue.isEmpty)
        #expect(image.wrappedValue.identifier.isEmpty)
        text.wrappedValue = "Late edit"
        image.wrappedValue.altText = "Late alt text"
        #expect(editor.draft.bullets.isEmpty)
    }

    @Test
    func removingAnEarlierBulletKeepsEditsOnTheCorrectRow() throws {
        @Bindable var editor = Editor()
        editor.draft.addBullet()
        editor.draft.addBullet()
        let first = try #require(editor.draft.bullets.first?.id)
        let last = try #require(editor.draft.bullets.last?.id)
        let removed = $editor.draft[bulletID: first]
        let remaining = $editor.draft[bulletID: last]

        editor.draft.removeBullet(id: first)
        remaining.text.wrappedValue = "Still here"
        removed.text.wrappedValue = "Late edit"
        editor.draft[bulletID: first].image.identifier = UUID().uuidString

        #expect(editor.draft.bullets.map(\.id) == [last])
        #expect(editor.draft.bullets.first?.text == "Still here")
        #expect(editor.draft.bullets.first?.image.identifier == "")
    }
}
