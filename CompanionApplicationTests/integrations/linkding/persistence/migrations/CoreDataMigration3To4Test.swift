//
// CoreDataMigration3To4Test.swift
// Created by Christian Wilhelm
//

import XCTest
@testable import CompanionApplication

import CoreData

final class CoreDataMigration3To4Test: XCTestCase {
    private func loadManagedObjectModel(name: String) -> NSManagedObjectModel {
        let url = Bundle(for: BookmarkCompanionPersistentContainer.self)
            .url(forResource: "LinkdingModel", withExtension: "momd")!
            .appendingPathComponent(name)
            .appendingPathExtension("mom")
        return NSManagedObjectModel(contentsOf: url)!
    }

    private func openStore(url: URL, model: NSManagedObjectModel) throws -> NSManagedObjectContext {
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
        // Same options as in LinkdingPersistenceController
        try coordinator.addPersistentStore(ofType: NSSQLiteStoreType, configurationName: nil, at: url, options: [
            NSMigratePersistentStoresAutomaticallyOption: true,
            NSInferMappingModelAutomaticallyOption: true
        ])
        let context = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
        context.persistentStoreCoordinator = coordinator
        return context
    }

    func testMigrationKeepsDataAndLeavesNotesUnknown() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Linkding.sqlite")

        let source = try self.openStore(url: url, model: self.loadManagedObjectModel(name: "LinkdingModel 3"))
        let tag = NSEntityDescription.insertNewObject(forEntityName: "Tag", into: source)
        tag.setValue(200, forKey: "serverId")
        tag.setValue(UUID(), forKey: "internalId")
        tag.setValue("dummy-tag", forKey: "name")
        tag.setValue(true, forKey: "favorite")
        let bookmark = NSEntityDescription.insertNewObject(forEntityName: "Bookmark", into: source)
        bookmark.setValue(100, forKey: "serverId")
        bookmark.setValue(UUID(), forKey: "internalId")
        bookmark.setValue("https://www.github.com", forKey: "url")
        for key in ["isArchived", "unread", "shared", "locallyDeleted", "locallyModified"] {
            bookmark.setValue(false, forKey: key)
        }
        bookmark.setValue(NSSet(object: tag), forKey: "relTags")
        try source.save()
        for store in source.persistentStoreCoordinator!.persistentStores {
            try source.persistentStoreCoordinator!.remove(store)
        }

        let target = try self.openStore(url: url, model: self.loadManagedObjectModel(name: "LinkdingModel 4"))
        let bookmarks = try target.fetch(NSFetchRequest<NSManagedObject>(entityName: "Bookmark"))
        XCTAssertEqual(bookmarks.count, 1)
        XCTAssertEqual(bookmarks.first?.value(forKey: "url") as? String, "https://www.github.com")
        XCTAssertNil(bookmarks.first?.value(forKey: "notes"))
        XCTAssertEqual((bookmarks.first?.value(forKey: "relTags") as? NSSet)?.count, 1)

        let tags = try target.fetch(NSFetchRequest<NSManagedObject>(entityName: "Tag"))
        XCTAssertEqual(tags.count, 1)
        XCTAssertEqual(tags.first?.value(forKey: "favorite") as? Bool, true)
        XCTAssertEqual(tags.first?.value(forKey: "locallyDeleted") as? Bool, false)
    }
}
