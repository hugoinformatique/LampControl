import Foundation
import XCTest
@testable import LampControl

enum Fixture {
    static let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")
    static let resources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/LampControl/Resources")

    /// Captured from Home Assistant 2026.12.3 running its own demo integration.
    static func statesData() throws -> Data {
        try Data(contentsOf: directory.appendingPathComponent("home-assistant-states.json"))
    }

    static func entity(_ id: String) throws -> HomeAssistantEntity {
        let all = try JSONDecoder().decode([HomeAssistantEntity].self, from: statesData())
        return try XCTUnwrap(all.first { $0.entityID == id }, "missing fixture \(id)")
    }

    static func json(_ text: String) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: Data(text.utf8))
    }
}

/// Answers URLSession requests in-process and records them.
final class StubServer: URLProtocol {
    typealias Answer = (status: Int, body: Data)
    private static let lock = NSLock()
    nonisolated(unsafe) private static var handler: ((URLRequest) -> Answer?)?
    nonisolated(unsafe) private static var recorded: [URLRequest] = []

    static func session(_ handler: @escaping (URLRequest) -> Answer?) -> URLSession {
        lock.withLock {
            self.handler = handler
            recorded = []
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubServer.self]
        return URLSession(configuration: configuration)
    }

    static var requests: [URLRequest] { lock.withLock { recorded } }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let handler = Self.lock.withLock { () -> ((URLRequest) -> Answer?)? in
            Self.recorded.append(request)
            return Self.handler
        }
        guard let url = request.url, let answer = handler?(request),
              let response = HTTPURLResponse(url: url, statusCode: answer.status, httpVersion: nil, headerFields: nil) else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: answer.body)
        client?.urlProtocolDidFinishLoading(self)
    }
}

extension LampDevice {
    static func stub(_ id: String, provider: LightProviderKind = .wiz, name: String? = nil, color: HSVColor? = nil) -> LampDevice {
        LampDevice(
            id: "\(provider.rawValue):\(id)", providerID: provider, nativeID: id, name: name ?? id,
            online: true, power: true, brightness: 60, temperature: 3000, color: color, workMode: nil,
            capabilities: LightCapabilities(
                switchCode: "state",
                brightness: NumericCapability(code: "brightness", min: 1, max: 100, step: 1),
                temperature: NumericCapability(code: "temp", min: 2200, max: 6500, step: 100),
                colorCode: color == nil ? nil : "rgb", colorValueScale: nil, workModeCode: nil
            )
        )
    }
}

extension HomeDevice {
    static func stub(_ id: String, provider: LightProviderKind = .homeAssistant, name: String? = nil, _ state: DeviceState) -> HomeDevice {
        HomeDevice(id: "\(provider.rawValue):\(id)", providerID: provider, nativeID: id, name: name ?? id, online: true, state: state)
    }
}
