//
// LinkdingTagRepository.swift
// Created by Christian Wilhelm
//

import Foundation

public class LinkdingTagRepository {
    private let tagStore: LinkdingTagStore

    public init(tagStore: LinkdingTagStore) {
        self.tagStore = tagStore
    }
    
    public func createTag(tag: TagModel) -> LinkdingTagEntity {
        var entity: LinkdingTagEntity!
        LinkdingPersistenceController.shared.viewContext.performAndWait {
            if let deletedTag = self.getLocallyDeletedByName(name: tag.name) {
                deletedTag.restore()
                entity = deletedTag
            } else {
                entity = self.getOrCreateEntity(serverId: tag.serverId, name: tag.name)
                entity.updateServerData(serverId: tag.serverId ?? 0, name: tag.name, dateAdded: tag.dateAdded)
            }
            try? LinkdingPersistenceController.shared.viewContext.save()
        }
        return entity
    }
    
    public func updateTag(entity: LinkdingTagEntity, updateData: TagModel) {
        LinkdingPersistenceController.shared.viewContext.perform {
            entity.updateServerData(serverId: updateData.serverId ?? 0, name: updateData.name, dateAdded: updateData.dateAdded)
            try? LinkdingPersistenceController.shared.viewContext.save()
        }
    }

    public func setFavorite(tag: LinkdingTagEntity, favorite: Bool) {
        LinkdingPersistenceController.shared.viewContext.performAndWait {
            tag.setFavorite(favorite: favorite)
            try? LinkdingPersistenceController.shared.viewContext.save()
        }
    }

    public func markAsDeleted(tag: LinkdingTagEntity) {
        LinkdingPersistenceController.shared.viewContext.performAndWait {
            if (tag.localOnly) {
                LinkdingPersistenceController.shared.viewContext.delete(tag)
            } else {
                tag.markAsDeleted()
            }
            try? LinkdingPersistenceController.shared.viewContext.save()
        }
    }

    public func restoreTag(tag: LinkdingTagEntity) {
        LinkdingPersistenceController.shared.viewContext.performAndWait {
            tag.restore()
            try? LinkdingPersistenceController.shared.viewContext.save()
        }
    }

    public func batchApplyChanges(models: [TagModel]) {
        LinkdingPersistenceController.shared.viewContext.performAndWait {
            models.forEach {
                let entity = self.getOrCreateEntity(serverId: $0.serverId, name: $0.name)
                entity.updateServerData(serverId: $0.serverId ?? 0, name: $0.name, dateAdded: $0.dateAdded)
            }
            try? LinkdingPersistenceController.shared.viewContext.save()
        }
    }
    
    public func batchDeleteServerIds(serverIds: [Int]) {
        LinkdingPersistenceController.shared.viewContext.performAndWait {
            for serverId in serverIds {
                guard let tag = self.tagStore.getByServerId(serverId: serverId) else {
                    continue
                }
                LinkdingPersistenceController.shared.viewContext.delete(tag)
            }
            try? LinkdingPersistenceController.shared.viewContext.save()
        }
    }
    
    private func getLocallyDeletedByName(name: String) -> LinkdingTagEntity? {
        return self.tagStore.onlyLocallyDeletedTags
            .first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    private func getOrCreateEntity(serverId: Int?, name: String) -> LinkdingTagEntity {
        guard let id = serverId else {
            return LinkdingTagEntity.createTag(moc: LinkdingPersistenceController.shared.viewContext, name: name)
        }
        
        guard let entity = self.tagStore.getByServerId(serverId: id) else {
            return LinkdingTagEntity.createTag(moc: LinkdingPersistenceController.shared.viewContext, name: name)
        }
        
        return entity
    }
}
