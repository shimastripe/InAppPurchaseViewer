//
//  RetentionMessagingView.swift
//  InAppPurchaseViewer
//

import IAPInterface
import IAPModel
import SwiftUI

struct RetentionMessagingView: View {
    @Environment(IAPModel.self)
    private var model

    var body: some View {
        @Bindable var model = model
        let messaging = model.retentionMessaging
        let execute: (RetentionMessagingModel.Action) -> Void = { [model] action in
            Task {
                await model.execute(
                    action: .retentionMessaging(action, environment: messaging.environment))
            }
        }

        VStack(spacing: 0) {
            RetentionMessagingHeader()
            Divider().padding(.horizontal)
            Form {
                RealtimeURLSection(messaging: messaging, execute: execute)
                if messaging.environment == .sandbox {
                    PerformanceTestSection(messaging: messaging, execute: execute)
                    PerformanceTestResultsContent(messaging: messaging, execute: execute)
                }
            }
            .formStyle(.grouped)
            .textFieldStyle(.roundedBorder)
            .disabled(messaging.isLoading)
            .id(messaging.environment)
        }
        .toolbar {
            ToolbarItem {
                RetentionEnvironmentPicker(selection: $model.environment)
            }
        }
    }
}

struct RetentionEnvironmentPicker: View {
    @Binding var selection: ServerEnvironment

    var body: some View {
        Picker("Environment", selection: $selection) {
            ForEach(ServerEnvironment.allCases) {
                Label("\($0.description)", systemImage: $0.symbol)
                    .labelStyle(.titleAndIcon)
                    .tint($0.symbolColor)
                    .tag($0)
            }
        }
        .labelsHidden()
    }
}

private struct RetentionMessagingHeader: View {
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Retention Messaging API").font(.title)
                Text(
                    "Configure the endpoint that receives real-time retention requests from the App Store. [Documentation](https://developer.apple.com/documentation/retentionmessaging)"
                )
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            Image(systemName: "bubble.left.and.bubble.right").font(.largeTitle).scenePadding()
        }
        .padding()
    }
}

private struct RealtimeURLSection: View {
    @Bindable var messaging: RetentionMessagingModel
    let execute: (RetentionMessagingModel.Action) -> Void

    @State private var isConfirmingProductionURL = false

    var body: some View {
        Section {
            TextField(
                "Realtime URL", text: $messaging.realtimeURL,
                prompt: Text(verbatim: "https://example.com/retention")
            )
            .autocorrectionDisabled()
            .onSubmit(submit)

            if !messaging.realtimeURL.isEmpty, messaging.validatedURL == nil {
                Text("Enter an HTTPS URL of up to 256 characters.")
                    .foregroundStyle(.red)
            }

            if case .success(let url) = messaging.realtimeURLState {
                if let url {
                    LabeledContent("Configured URL", value: url).textSelection(.enabled)
                } else {
                    Text("No URL configured.").foregroundStyle(.secondary)
                }
            } else if let error = messaging.realtimeURLState.presentsError {
                Text(error.localizedDescription).foregroundStyle(.red).textSelection(.enabled)
            }

            HStack {
                Spacer()
                if messaging.realtimeURLState.isLoading {
                    ProgressView().controlSize(.small)
                }
                Button("Get") { execute(.fetchRealtimeURL) }
                    .buttonStyle(.bordered)
                Button("Submit", action: submit)
                    .buttonStyle(.borderedProminent)
                    .disabled(messaging.validatedURL == nil)
            }
        } header: {
            Text("\(messaging.environment.description) Realtime URL")
        } footer: {
            if messaging.environment == .production {
                Text(
                    "Your server must pass the Sandbox performance test before you can set the production URL."
                )
            }
        }
        .confirmationDialog(
            "Update the production URL?", isPresented: $isConfirmingProductionURL,
            titleVisibility: .visible, presenting: messaging.validatedURL
        ) { url in
            Button("Submit to Production") { execute(.configureRealtimeURL(url)) }
            Button("Cancel", role: .cancel) {}
        } message: { url in
            Text(url)
        }
    }

    private func submit() {
        guard let url = messaging.validatedURL else { return }
        if messaging.environment == .production {
            isConfirmingProductionURL = true
        } else {
            execute(.configureRealtimeURL(url))
        }
    }
}

private struct PerformanceTestSection: View {
    @Bindable var messaging: RetentionMessagingModel
    let execute: (RetentionMessagingModel.Action) -> Void

    var body: some View {
        Section {
            HStack {
                TextField("Original Transaction ID", text: $messaging.originalTransactionID)
                if messaging.performanceTestState.isLoading {
                    ProgressView().controlSize(.small)
                }
                Button("Run Test") { execute(.initiatePerformanceTest) }
                    .buttonStyle(.bordered)
                    .disabled(!messaging.canInitiatePerformanceTest)
            }
            if let error = messaging.performanceTestState.presentsError {
                Text(error.localizedDescription).foregroundStyle(.red).textSelection(.enabled)
            }
        } header: {
            Text("Performance Test")
        } footer: {
            Text(
                "Submit URL changes before testing. Use the original transaction ID of an active auto-renewable subscription in Sandbox."
            )
        }
    }
}

private struct PerformanceTestResultsContent: View {
    @Bindable var messaging: RetentionMessagingModel
    let execute: (RetentionMessagingModel.Action) -> Void

    var body: some View {
        Section("Test Results") {
            HStack {
                TextField("Request ID", text: $messaging.requestID)
                    .autocorrectionDisabled()
                    .onSubmit { execute(.fetchPerformanceTestResults) }
                if !messaging.requestCandidates.isEmpty {
                    Menu("Recent Requests") {
                        ForEach(messaging.requestCandidates, id: \.requestID) { candidate in
                            let requestID = candidate.requestID.uuidString
                            let title = "\(candidate.originalTransactionID) → \(requestID)"
                            Button(title) {
                                messaging.requestID = requestID
                            }
                        }
                    }
                    .fixedSize()
                }
                if messaging.resultsState.isLoading {
                    ProgressView().controlSize(.small)
                }
                Button("Get Results") { execute(.fetchPerformanceTestResults) }
                    .buttonStyle(.bordered)
                    .disabled(messaging.testRequestID == nil)
            }
            if !messaging.requestID.isEmpty, messaging.testRequestID == nil {
                Text("Enter a valid request UUID.").foregroundStyle(.red)
            }
            if let error = messaging.resultsState.presentsError {
                Text(error.localizedDescription).foregroundStyle(.red).textSelection(.enabled)
            }
        }

        if let results = messaging.resultsState.value {
            Section {
                PerformanceTestResults(results: results)
            }
        } else if case .waiting = messaging.resultsState,
            let test = messaging.performanceTestState.value,
            test.requestId == messaging.testRequestID
        {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Test started. Use Get Results to check its status.")
                    PerformanceTestCriteria(config: test.config)
                }
            }
        }
    }
}

private struct PerformanceTestResults: View {
    let results: PerformanceTestResultResponse

    private var statusColor: Color? {
        switch results.result {
        case .pass: .green
        case .fail: .red
        case .pending, nil: nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LabeledContent("Status") {
                Text(results.rawResult).foregroundStyle(statusColor ?? .secondary)
            }
            .bold()
            LabeledContent("Target URL", value: results.target).textSelection(.enabled)
            LabeledContent("Pending requests", value: results.numPending, format: .number)
            LabeledContent(
                "Success rate", value: Double(results.successRate) / 100, format: .percent)
            LabeledContent("Average response time") {
                Text("\(results.responseTimes.average) ms")
            }
            ForEach(results.rawFailures.sorted(by: { $0.key < $1.key }), id: \.key) { failure in
                LabeledContent(failure.key, value: failure.value, format: .number)
            }
            PerformanceTestCriteria(config: results.config)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay {
            if let statusColor {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(statusColor, lineWidth: 1.5)
                    .padding(-10)  // Extend over the grouped form's existing row insets.
                    .allowsHitTesting(false)
            }
        }
    }
}

private struct PerformanceTestCriteria: View {
    let config: PerformanceTestConfig

    var body: some View {
        LabeledContent("Total requests", value: config.totalRequests, format: .number)
        LabeledContent(
            "Required success rate", value: Double(config.successRateThreshold) / 100,
            format: .percent)
        LabeledContent("Response time limit") {
            Text("\(config.responseTimeThreshold) ms")
        }
    }
}
