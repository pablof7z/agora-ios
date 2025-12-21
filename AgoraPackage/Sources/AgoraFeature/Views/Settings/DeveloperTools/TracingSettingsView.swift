import SwiftUI

public struct TracingSettingsView: View {
    @State private var tracingService = TracingService.shared
    @State private var endpointInput: String = ""

    public init() {}

    public var body: some View {
        Form {
            Section {
                Toggle("Enable Tracing", isOn: $tracingService.isEnabled)
            } header: {
                Text("OpenTelemetry")
            } footer: {
                Text("Send distributed traces to Jaeger/OTLP endpoint for debugging and observability")
            }

            Section {
                TextField("Endpoint URL", text: $endpointInput)
                    .textContentType(.URL)
                    .autocapitalization(.none)
                    .keyboardType(.URL)
                    .onAppear {
                        endpointInput = tracingService.jaegerEndpoint
                    }

                Button("Save Endpoint") {
                    tracingService.jaegerEndpoint = endpointInput
                }
                .disabled(endpointInput == tracingService.jaegerEndpoint)
            } header: {
                Text("Jaeger/OTLP Endpoint")
            } footer: {
                Text("Use HTTP/HTTPS endpoint for OTLP (e.g., http://localhost:4318 for Jaeger)")
                    .font(.caption)
            }

            Section {
                LabeledContent("Current Endpoint") {
                    Text(tracingService.jaegerEndpoint)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                LabeledContent("Status") {
                    Text(tracingService.isEnabled ? "Active" : "Disabled")
                        .font(.caption)
                        .foregroundStyle(tracingService.isEnabled ? .green : .secondary)
                }
            }

            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text("About OpenTelemetry")
                        .font(.headline)

                    Text("OpenTelemetry provides distributed tracing capabilities that help track operations across the app. Traces are exported to a compatible OTLP endpoint like Jaeger for visualization and analysis.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Text("Default endpoint: http://localhost:4318")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospaced()
                }
            }
        }
        .navigationTitle("Tracing")
    }
}
