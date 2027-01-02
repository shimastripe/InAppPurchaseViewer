//
//  RetentionMessageEditor.swift
//  InAppPurchaseViewer
//

import IAPInterface
import IAPModel
import SwiftUI
import UniformTypeIdentifiers

struct RetentionMessageEditor: View {
    @State var draft: RetentionMessageDraft
    let messages: RetentionMessagesModel
    let environment: ServerEnvironment
    let execute: (RetentionMessagesModel.Action) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isConfirming = false
    @State private var isImporting = false
    @State private var isValidating = false
    @State private var uploadBulletID: UUID?
    @State private var png: RetentionMessagePNG?
    @State private var fileError: String?

    private var requestError: IAPError? {
        if png != nil { return messages.imageUploadState.presentsError }
        return messages.uploadState.presentsError ?? messages.imagesState.presentsError
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("New Message").font(.title2).bold()
                Spacer()
                Label(environment.description, systemImage: environment.symbol)
            }
            .padding()
            RetentionMessageForm(
                draft: $draft, messages: messages,
                refreshImages: { execute(.fetchImages) },
                choosePNG: { bulletID in
                    messages.clearImageUploadError()
                    uploadBulletID = bulletID
                    isImporting = true
                }
            )
            .disabled(messages.isLoading || isValidating || png != nil)
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.png]) { result in
                Task {
                    isValidating = true
                    defer { isValidating = false }
                    fileError = nil
                    do {
                        png = try await RetentionMessagePNG.load(
                            url: result.get(), forBullet: uploadBulletID != nil)
                    } catch {
                        fileError = error.localizedDescription
                    }
                }
            }
            .onChange(of: messages.imageUploadState.value) { _, imageID in
                guard let imageID, imageID == png?.id else { return }
                if let uploadBulletID {
                    draft[bulletID: uploadBulletID].image.identifier = imageID.uuidString
                } else {
                    draft.image.identifier = imageID.uuidString
                }
                png = nil
            }
            if let fileError {
                Text(fileError).foregroundStyle(.red).padding(.horizontal)
            }
            if let error = requestError {
                Text(error.localizedDescription).foregroundStyle(.red)
                    .textSelection(.enabled).padding(.horizontal)
            }
            HStack {
                if messages.isLoading {
                    ProgressView().controlSize(.small)
                } else if isValidating {
                    ProgressView("Checking PNG…").controlSize(.small)
                }
                if let png {
                    Text(verbatim: "\(png.filename) · \(png.width) × \(png.height)")
                        .lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("Cancel") { self.png = nil }.keyboardShortcut(.cancelAction)
                    Button("Upload to \(environment.description)") {
                        execute(.uploadImage(png, editorID: draft.id))
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Spacer()
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                    Button("Submit") {
                        if environment == .production {
                            isConfirming = true
                        } else {
                            execute(.submit(draft))
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isValidating || !messages.canSubmit(draft))
                }
            }
            .disabled(messages.isLoading)
            .padding()
        }
        .frame(minWidth: 580, idealWidth: 640, minHeight: 460, idealHeight: 620)
        .interactiveDismissDisabled(messages.isLoading)
        .confirmationDialog(
            "Submit this message to Production?", isPresented: $isConfirming,
            titleVisibility: .visible
        ) {
            Button("Submit to Production") { execute(.submit(draft)) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(verbatim: "\(draft.header)\n\(draft.body)\n\(draft.messageID)")
        }
    }
}

private struct RetentionMessageForm: View {
    @Binding var draft: RetentionMessageDraft
    let messages: RetentionMessagesModel
    let refreshImages: () -> Void
    let choosePNG: (UUID?) -> Void

    var body: some View {
        Form {
            Section {
                HStack {
                    TextField("Message ID", text: $draft.messageID)
                        .autocorrectionDisabled()
                    Button("Generate ID") { draft.messageID = UUID().uuidString }
                }
                if let id = draft.identifier {
                    if !messages.isAvailable(id) {
                        Text("This message ID is already in use. Generate a new ID.")
                            .foregroundStyle(.red)
                    }
                } else {
                    Text("Enter a valid message UUID.").foregroundStyle(.red)
                }
                MessageTextField(
                    title: "Header", text: $draft.header,
                    limit: RetentionMessageDraft.headerLimit)
                MessageTextField(
                    title: "Body", text: $draft.body, limit: RetentionMessageDraft.bodyLimit)
            } footer: {
                Text("Submitting creates a new message. Previous submissions remain unchanged.")
            }

            Section {
                Toggle("Include an image", isOn: $draft.includesImage)
                if draft.includesImage {
                    Toggle("Place header above image", isOn: $draft.headerAboveImage)
                    MessageImageField(image: $draft.image, forBullet: false, messages: messages) {
                        choosePNG(nil)
                    }
                }
            } header: {
                HStack {
                    Text("Message Image")
                    Spacer()
                    Button("Refresh Images", action: refreshImages)
                }
            } footer: {
                Text(
                    "Images and bullet points are for text-based messages. Apple reviews images separately."
                )
            }

            ForEach(draft.bullets) { bullet in
                let id = bullet.id
                Section {
                    MessageTextField(
                        title: "Text", text: $draft[bulletID: id].text,
                        limit: RetentionMessageDraft.bulletLimit)
                    MessageImageField(
                        image: $draft[bulletID: id].image, forBullet: true, messages: messages
                    ) {
                        choosePNG(id)
                    }
                } header: {
                    HStack {
                        Text("Bullet Point")
                        Spacer()
                        Button("Remove", role: .destructive) {
                            draft.removeBullet(id: id)
                        }
                    }
                }
            }
            Button("Add Bullet Point") { draft.addBullet() }
                .disabled(draft.bullets.count >= RetentionMessageDraft.maxBullets)
        }
        .formStyle(.grouped)
        .textFieldStyle(.roundedBorder)
    }
}

private struct MessageTextField: View {
    let title: LocalizedStringKey
    @Binding var text: String
    let limit: Int

    var body: some View {
        let count = text.unicodeScalars.count
        HStack(alignment: .firstTextBaseline) {
            TextField(title, text: $text, axis: .vertical)
                .lineLimit(1 ... 5)
            Text(verbatim: "\(count)/\(limit)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(count > limit ? Color.red : Color.secondary)
        }
    }
}

private struct MessageImageField: View {
    @Binding var image: RetentionMessageDraft.Image
    let forBullet: Bool
    let messages: RetentionMessagesModel
    let choosePNG: () -> Void

    private var choices: [RetentionMessagesModel.Image] {
        messages.images.filter { ($0.size == .bulletPoint) == forBullet }
    }

    var body: some View {
        let choices = self.choices
        HStack {
            TextField("Image ID", text: $image.identifier)
                .autocorrectionDisabled()
            Menu("Choose") {
                ForEach(choices) { item in
                    let title = "\(item.id.uuidString) · \(item.state ?? "—")"
                    Button(title) { image.identifier = item.id.uuidString }
                }
            }
            .fixedSize()
            .disabled(choices.isEmpty)
            Button("Choose PNG…", action: choosePNG)
        }
        if let item = messages.image(for: image.imageID) {
            if (item.size == .bulletPoint) != forBullet {
                Text("Choose an image that matches this use.").foregroundStyle(.red)
            } else {
                LabeledContent(item.size.rawValue) {
                    RetentionReviewState(value: item.state)
                }
            }
        } else if !image.identifier.isEmpty, image.imageID == nil {
            Text("Enter a valid image UUID.").foregroundStyle(.red)
        }
        MessageTextField(
            title: "Alt text", text: $image.altText, limit: RetentionMessageDraft.altTextLimit)
        if forBullet {
            Text("Opaque PNG · 1024 × 1024 px").font(.caption).foregroundStyle(.secondary)
        } else {
            Text("Opaque PNG · 3840 × 160–2160 px or 5244 × 2950 px")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
