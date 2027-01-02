//
//  RetentionMessagesView.swift
//  InAppPurchaseViewer
//

import IAPInterface
import IAPModel
import SwiftUI

struct RetentionMessagesView: View {
    @Environment(IAPModel.self)
    private var model

    var body: some View {
        @Bindable var model = model
        let environment = model.environment
        let messages = model.retentionMessaging.messages
        RetentionMessagesContent(messages: messages, environment: environment) { [model] action in
            Task {
                await model.execute(
                    action: .retentionMessaging(.messages(action), environment: environment))
            }
        }
        .id(environment)
        .toolbar {
            ToolbarItem {
                RetentionEnvironmentPicker(selection: $model.environment)
            }
        }
    }
}

private struct RetentionMessagesContent: View {
    @Bindable var messages: RetentionMessagesModel
    let environment: ServerEnvironment
    let execute: (RetentionMessagesModel.Action) -> Void

    @State private var search = ""

    private var rows: [RetentionMessagesModel.Message] {
        guard !search.isEmpty else { return messages.items }
        return messages.items.filter {
            $0.id.uuidString.localizedCaseInsensitiveContains(search)
                || $0.content?.header.localizedCaseInsensitiveContains(search) == true
        }
    }

    var body: some View {
        let rows = self.rows
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Messages").font(.title)
                    Text(
                        "Submit retention messages and check their review status. [Documentation](https://developer.apple.com/documentation/retentionmessaging/upload-message)"
                    )
                    .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "text.bubble").font(.largeTitle)
            }
            .padding([.horizontal, .top])
            Divider()
            HStack {
                TextField("Filter by ID or header", text: $search)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 240)
                Spacer()
                if messages.isLoading {
                    ProgressView().controlSize(.small)
                } else if let updated = messages.listState.value {
                    Text("Updated \(updated, format: .dateTime.hour().minute().second())")
                        .foregroundStyle(.secondary)
                }
                Button("Refresh") { execute(.fetchMessages) }
                Button("New Message") { messages.compose() }
                    .buttonStyle(.borderedProminent)
            }
            .disabled(messages.isLoading)
            if let error = messages.listState.presentsError {
                Text(error.localizedDescription).foregroundStyle(.red).textSelection(.enabled)
            }
            if messages.items.isEmpty {
                if case .waiting = messages.listState {
                    ContentUnavailableView(
                        "Refresh to load \(environment.description) messages",
                        systemImage: "text.bubble"
                    )
                    .frame(maxHeight: .infinity)
                } else if messages.listState.value != nil {
                    ContentUnavailableView("No messages", systemImage: "text.bubble")
                        .frame(maxHeight: .infinity)
                } else {
                    Spacer()
                }
            } else {
                VSplitView {
                    Table(rows, selection: $messages.selection) {
                        TableColumn("Message ID") { message in
                            Text(message.id.uuidString).monospacedDigit()
                        }
                        .width(min: 270, ideal: 310)
                        TableColumn("Status") { message in
                            RetentionReviewState(value: message.status?.rawMessageState)
                        }
                        .width(min: 110, ideal: 140)
                        TableColumn("Header") { message in
                            Text(message.content?.header ?? "—").lineLimit(1)
                        }
                    }
                    .frame(minHeight: 130)
                    .overlay {
                        if rows.isEmpty {
                            ContentUnavailableView.search(text: search)
                        }
                    }
                    if let selected = rows.first(where: { $0.id == messages.selection }) {
                        RetentionMessageDetails(message: selected, messages: messages)
                            .id(selected.id)
                            .frame(minHeight: 160, idealHeight: 280)
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .sheet(item: $messages.editor) { draft in
            RetentionMessageEditor(
                draft: draft, messages: messages, environment: environment, execute: execute)
        }
        .onChange(of: messages.uploadState.value) { _, id in
            if id != nil { search = "" }
        }
    }
}

private struct RetentionMessageDetails: View {
    let message: RetentionMessagesModel.Message
    let messages: RetentionMessagesModel

    var body: some View {
        Form {
            Section {
                LabeledContent("Message ID", value: message.id.uuidString)
                LabeledContent("Status") {
                    RetentionReviewState(value: message.status?.rawMessageState)
                }
                if let body = message.content {
                    LabeledContent("Header", value: body.header)
                    LabeledContent("Body", value: body.body)
                    if let image = body.image {
                        LabeledContent(
                            "Header position", value: body.headerPosition?.rawValue ?? "ABOVE_BODY")
                        RetentionImageDetails(
                            id: image.imageIdentifier, altText: image.altText, messages: messages)
                    }
                }
            } header: {
                HStack {
                    if messages.uploadState.value == message.id {
                        Label("Submitted", systemImage: "checkmark.circle")
                    } else {
                        Text("Message Details")
                    }
                    Spacer()
                    if let content = message.content {
                        Button("Edit as New") { messages.compose(copying: content) }
                            .disabled(messages.isLoading)
                    }
                }
            } footer: {
                if message.content == nil {
                    Text(
                        "Apple returns only the message ID and status. Content is available for messages submitted during this session."
                    )
                } else if message.status == nil {
                    Text("Apple hasn't returned a status for this ID. Refresh to check again.")
                }
            }
            if let bullets = message.content?.bulletPoints {
                ForEach(Array(bullets.enumerated()), id: \.offset) { index, bullet in
                    Section("Bullet point \(index + 1)") {
                        LabeledContent("Text", value: bullet.text)
                        RetentionImageDetails(
                            id: bullet.imageIdentifier, altText: bullet.altText, messages: messages)
                    }
                }
            }
            if let error = messages.imagesState.presentsError {
                Text(error.localizedDescription).foregroundStyle(.red)
            }
        }
        .textSelection(.enabled)
        .formStyle(.grouped)
    }
}

private struct RetentionImageDetails: View {
    let id: UUID
    let altText: String
    let messages: RetentionMessagesModel

    var body: some View {
        LabeledContent("Image ID", value: id.uuidString)
        LabeledContent("Image status") {
            RetentionReviewState(value: messages.image(for: id)?.state)
        }
        LabeledContent("Alt text", value: altText)
    }
}

struct RetentionReviewState: View {
    let value: String?

    private var color: Color {
        switch value {
        case "APPROVED": .green
        case "REJECTED": .red
        case "PENDING": .orange
        default: .secondary
        }
    }

    var body: some View {
        Text(value ?? "—").bold().foregroundStyle(color)
    }
}
