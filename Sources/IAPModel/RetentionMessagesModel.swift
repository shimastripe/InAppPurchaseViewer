//
//  RetentionMessagesModel.swift
//  InAppPurchaseViewer
//

import Dependencies
import Foundation
import IAPInterface
import Observation

@MainActor
@Observable
public final class RetentionMessagesModel {
    public enum Action {
        case fetchMessages
        case fetchImages
        case uploadImage(RetentionMessagePNG, editorID: UUID)
        case submit(RetentionMessageDraft)
    }

    public struct Message: Identifiable, Equatable {
        public let id: UUID
        public let status: RetentionMessageStatus?
        public let content: RetentionMessageBody?
    }

    public struct Image: Identifiable, Equatable {
        public let id: UUID
        public let size: RetentionImageSize
        public let state: String?
    }

    public private(set) var items: [Message] = []
    public private(set) var listState: LoadingViewState<Date> = .waiting
    public private(set) var uploadState: LoadingViewState<UUID> = .waiting
    public private(set) var imagesState: LoadingViewState<Date> = .waiting
    public private(set) var imageUploadState: LoadingViewState<UUID> = .waiting
    public private(set) var images: [Image] = []
    private var uploadedImages: [UUID: RetentionImageSize] = [:]
    public var selection: UUID?
    public var editor: RetentionMessageDraft?

    nonisolated init() {}

    public var isLoading: Bool {
        listState.isLoading || uploadState.isLoading || imagesState.isLoading
            || imageUploadState.isLoading
    }

    public var selectedMessage: Message? {
        guard let selection else { return nil }
        return items.first { $0.id == selection }
    }

    public func compose(copying content: RetentionMessageBody? = nil) {
        guard !isLoading else { return }
        uploadState.clear()
        imageUploadState.clear()
        editor = RetentionMessageDraft(copying: content)
    }

    public func isAvailable(_ id: UUID) -> Bool {
        !items.contains { $0.id == id }
    }

    public func clearImageUploadError() {
        imageUploadState.clearFailure()
    }

    public func image(for id: UUID?) -> Image? {
        guard let id else { return nil }
        return images.first { $0.id == id }
    }

    public func canSubmit(_ draft: RetentionMessageDraft) -> Bool {
        submissionBody(for: draft) != nil
    }

    private func submissionBody(for draft: RetentionMessageDraft) -> RetentionMessageBody? {
        guard let id = draft.identifier, isAvailable(id), let body = draft.requestBody else {
            return nil
        }
        if image(for: body.image?.imageIdentifier)?.size == .bulletPoint { return nil }
        for point in body.bulletPoints ?? [] {
            if let image = image(for: point.imageIdentifier), image.size != .bulletPoint {
                return nil
            }
        }
        return body
    }

    func execute(
        action: Action, credential: IAPEnvironment, environment: ServerEnvironment
    ) async {
        guard !isLoading else { return }
        @Dependency(RetentionMessagingClient.self) var client

        switch action {
        case .fetchImages:
            await fetchImages(client: client, credential: credential, environment: environment)
            return
        case .uploadImage(let png, let editorID):
            guard editorID == editor?.id, uploadedImages[png.id] == nil else { return }
            imageUploadState.restartLoading()
            do {
                try await client.uploadImage(
                    imageID: png.id, data: png.data, size: png.size,
                    credential: credential, environment: environment)
                uploadedImages[png.id] = png.size
                images.insert(Image(id: png.id, size: png.size, state: nil), at: 0)
                imageUploadState.finishLoading(png.id)
                await fetchImages(client: client, credential: credential, environment: environment)
            } catch {
                imageUploadState.failLoading(
                    with: .requestError(message: error.localizedDescription))
            }
            return
        case .submit(let draft):
            guard draft.id == editor?.id, let id = draft.identifier,
                let body = submissionBody(for: draft)
            else { return }
            uploadState.restartLoading()
            do {
                try await client.uploadMessage(
                    messageID: id, message: body, credential: credential, environment: environment)
                items.insert(Message(id: id, status: nil, content: body), at: 0)
                selection = id
                uploadState.finishLoading(id)
                editor = nil
            } catch {
                uploadState.failLoading(with: .requestError(message: error.localizedDescription))
                return
            }
        case .fetchMessages:
            break
        }

        // Upload returns no review state. A failed refresh must not cause a second submission.
        listState.restartLoading()
        do {
            let statuses = try await client.fetchMessages(
                credential: credential, environment: environment)
            updateMessages(statuses)
            listState.finishLoading(.now)
        } catch {
            listState.failLoading(with: .requestError(message: error.localizedDescription))
        }
        if items.contains(where: { $0.content?.image != nil || $0.content?.bulletPoints != nil }) {
            await fetchImages(client: client, credential: credential, environment: environment)
        }
    }

    private func updateMessages(_ statuses: [RetentionMessageStatus]) {
        var byID: [UUID: RetentionMessageStatus] = [:]
        for status in statuses {
            if let id = status.messageIdentifier {
                byID[id] = status
            }
        }

        // The API only returns IDs and states. Keep local copies even before Apple lists them.
        let submitted = items.compactMap { item -> Message? in
            guard let content = item.content else { return nil }
            return Message(id: item.id, status: byID.removeValue(forKey: item.id), content: content)
        }
        items =
            submitted
            + byID.keys.sorted { $0.uuidString < $1.uuidString }.map {
                Message(id: $0, status: byID[$0], content: nil)
            }
        if selectedMessage == nil {
            selection = items.first?.id
        }
    }

    private func fetchImages(
        client: RetentionMessagingClient, credential: IAPEnvironment, environment: ServerEnvironment
    ) async {
        imagesState.restartLoading()
        do {
            let statuses = try await client.fetchImages(
                credential: credential, environment: environment)
            var byID = uploadedImages.mapValues { size in
                RetentionImageStatus(imageSize: size)
            }
            for status in statuses {
                if let id = status.imageIdentifier {
                    byID[id] = status
                }
            }
            images = byID.map { id, status in
                Image(
                    id: id, size: status.imageSize ?? uploadedImages[id] ?? .fullSize,
                    state: status.rawImageState)
            }.sorted { $0.id.uuidString < $1.id.uuidString }
            imagesState.finishLoading(.now)
        } catch {
            imagesState.failLoading(with: .requestError(message: error.localizedDescription))
        }
    }
}
