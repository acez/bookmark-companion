//
// LinkdingDashboardView.swift
// Created by Christian Wilhelm
//

import SwiftUI

public struct LinkdingDashboardView: View, BaseIntegrationDashboard {
    @AppStorage(SharedSettingKeys.useExperimentalDashboard.rawValue, store: AppStorageSupport.shared.sharedStore) var useExperimentalDashboard: Bool = false
    
    var openConfig: Binding<Bool>
    
    @Environment(\.scenePhase) var scenePhase
    let persistenceController = LinkdingPersistenceController.shared

    @StateObject var tagStore: LinkdingTagStore = LinkdingTagStore()
    @StateObject var bookmarkStore: LinkdingBookmarkStore = LinkdingBookmarkStore()
    
    public init(openConfig: Binding<Bool>) {
        self.openConfig = openConfig
    }
    
    var selectedView: some View {
        ZStack {
            if self.useExperimentalDashboard {
                Dashboard(bookmarkStore: self, tagStore: self, syncService: self, title: "Linkding") { preselectedTag in
                    LinkdingCreateBookmarkView(preselectedTagNames: preselectedTag.map { [$0.name] } ?? [])
                        .environmentObject(self.tagStore)
                        .environmentObject(self.bookmarkStore)
                }
            } else {
                TabView {
                    LinkdingBookmarkTabView(openConfig: self.openConfig)
                        .tabItem {
                            Image(systemName: "bookmark")
                            Text("Bookmarks")
                        }
                    LinkdingTagsTabView(openConfig: self.openConfig)
                        .tabItem {
                            Image(systemName: "tag")
                            Text("Tags")
                        }
                }
            }
        }
    }
    
    public var body: some View {
        self.selectedView
            .navigationBarTitleDisplayMode(.inline)
            .environment(\.managedObjectContext, persistenceController.viewContext)
            .environmentObject(self.tagStore)
            .environmentObject(self.bookmarkStore)
            .onAppear() {
                LinkdingPersistenceController.shared.setViewContextData(name: "viewContext", author: "BookmarkCompanion")
                
                // Migration of linkding token access to app group
                AccessTokenMigrationToAppGroup().migrate()

                Task {
                    let sync = LinkdingSyncClient(tagStore: self.tagStore, bookmarkStore: self.bookmarkStore)
                    try await sync.sync()
                }
            }
            .onChange(of: scenePhase) { oldPhase, newPhase in
                if newPhase == .active {
                    let sync = LinkdingSyncClient(tagStore: self.tagStore, bookmarkStore: self.bookmarkStore)
                    Task {
                        try await sync.sync()
                    }
                }
            }
    }
}

extension LinkdingDashboardView: BookmarkStore {
    public typealias ID = UUID

    public func filter(text: String?, filter: BookmarkStoreFilter?) -> [Bookmark<UUID>] {
        let unreadOnly = filter == .unread ? true : false
        return self.bookmarkStore
            .filtered(showArchived: false, showUnreadOnly: unreadOnly, filterText: text ?? "")
            .map { self.convertToBookmark(bookmark: $0) }
    }
    
    public func byTag(tag: Tag<UUID>) -> [Bookmark<UUID>] {
        return self.bookmarkStore
            .allBookmarks
            .filter { $0.tagNames.contains(tag.name) }
            .map { self.convertToBookmark(bookmark: $0) }
    }
    
    private func convertToBookmark(bookmark: LinkdingBookmarkEntity) -> Bookmark<UUID> {
        return Bookmark(id: bookmark.internalId, title: bookmark.displayTitle, url: bookmark.url, description: bookmark.displayDescription, notes: bookmark.notes, tags: bookmark.tags)
    }
}

extension LinkdingDashboardView: TagStore {
    public func filter(text: String?) -> [Tag<UUID>] {
        return self.tagStore
            .usedTags
            .filter {
                guard let text = text, !text.isEmpty else {
                    return true
                }
                return $0.name.lowercased().contains(text.lowercased())
            }
            .map { Tag(id: $0.id, name: $0.name, favorite: $0.favorite) }
    }

    public func setFavorite(tag: Tag<UUID>, favorite: Bool) {
        guard let entity = self.tagStore.getByInternalIdList(uuids: [tag.id]).first else {
            return
        }
        let repository = LinkdingTagRepository(tagStore: self.tagStore)
        repository.setFavorite(tag: entity, favorite: favorite)
    }

    public func deleteTag(tag: Tag<UUID>) async -> String? {
        guard let entity = self.tagStore.getByInternalIdList(uuids: [tag.id]).first else {
            return nil
        }
        let syncClient = LinkdingSyncClient(tagStore: self.tagStore, bookmarkStore: self.bookmarkStore)
        return await syncClient.deleteTag(tag: entity)
    }
}

extension LinkdingDashboardView: SyncService {
    func runFullSync() async {
        let sync = LinkdingSyncClient(tagStore: self.tagStore, bookmarkStore: self.bookmarkStore)
        try? await sync.sync()
    }
}
