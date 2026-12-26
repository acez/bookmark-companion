//
//  TagStore.swift
//  Created by Christian Wilhelm
//

import Foundation

public protocol TagStore<ID> {
    associatedtype ID: Hashable
    func filter(text: String?) -> [Tag<ID>]
    func setFavorite(tag: Tag<ID>, favorite: Bool)
    /// Returns a message for the user if the tag can not be deleted
    func deleteTag(tag: Tag<ID>) async -> String?
}
