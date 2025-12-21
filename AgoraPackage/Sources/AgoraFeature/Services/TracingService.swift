import Foundation
@preconcurrency import OpenTelemetryApi
@preconcurrency import OpenTelemetrySdk
@preconcurrency import OpenTelemetryProtocolExporterHttp
@preconcurrency import OpenTelemetryProtocolExporterCommon

@MainActor
@Observable
public final class TracingService: Sendable {
    public static let shared = TracingService()

    public var isEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: "tracing_enabled")
            if isEnabled {
                startTracing()
            } else {
                stopTracing()
            }
        }
    }

    public var jaegerEndpoint: String = "http://localhost:4318" {
        didSet {
            UserDefaults.standard.set(jaegerEndpoint, forKey: "jaeger_endpoint")
            if isEnabled {
                stopTracing()
                startTracing()
            }
        }
    }

    private var tracer: Tracer?

    private init() {
        isEnabled = UserDefaults.standard.bool(forKey: "tracing_enabled")
        jaegerEndpoint = UserDefaults.standard.string(forKey: "jaeger_endpoint") ?? "http://localhost:4318"

        if isEnabled {
            startTracing()
        }
    }

    private func startTracing() {
        var endpoint = jaegerEndpoint
        if !endpoint.hasSuffix("/v1/traces") {
            endpoint = endpoint.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/v1/traces"
        }

        guard let url = URL(string: endpoint) else {
            print("Invalid Jaeger endpoint URL: \(endpoint)")
            return
        }

        let config = OtlpConfiguration(timeout: 30)
        let exporter = OtlpHttpTraceExporter(endpoint: url, config: config)

        let spanProcessor = SimpleSpanProcessor(spanExporter: exporter)

        let tracerProvider = TracerProviderBuilder()
            .add(spanProcessor: spanProcessor)
            .with(resource: Resource(attributes: [
                "service.name": AttributeValue.string("agora-ios"),
                "service.version": AttributeValue.string(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown")
            ]))
            .build()

        OpenTelemetry.registerTracerProvider(tracerProvider: tracerProvider)
        tracer = OpenTelemetry.instance.tracerProvider.get(instrumentationName: "agora", instrumentationVersion: "1.0.0")

        print("OpenTelemetry tracing started with endpoint: \(endpoint)")
    }

    private func stopTracing() {
        tracer = nil
        print("OpenTelemetry tracing stopped")
    }

    // MARK: - Tracing API

    public func startSpan(_ name: String, attributes: [String: String] = [:]) -> Span? {
        guard isEnabled, let tracer else { return nil }

        let spanBuilder = tracer.spanBuilder(spanName: name)
        for (key, value) in attributes {
            spanBuilder.setAttribute(key: key, value: value)
        }
        return spanBuilder.startSpan()
    }

    public func withSpan<T>(_ name: String, attributes: [String: String] = [:], operation: () async throws -> T) async rethrows -> T {
        let span = startSpan(name, attributes: attributes)
        defer { span?.end() }

        do {
            let result = try await operation()
            span?.status = .ok
            return result
        } catch {
            span?.status = .error(description: error.localizedDescription)
            span?.setAttribute(key: "error.message", value: error.localizedDescription)
            throw error
        }
    }
}
