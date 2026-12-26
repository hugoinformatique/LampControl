import XCTest
@testable import LampControl

/// Payloads from the public Shelly documentation.
final class ShellyTests: XCTestCase {
    func testGen1Relays() throws {
        let components = ShellyMapper.gen1Components(
            settings: try Fixture.json(#"{"name":"Garage","mode":"relay","relays":[{"name":"Pompe"},{"name":null}],"rollers":[{}]}"#),
            status: try Fixture.json(#"{"relays":[{"ison":true},{"ison":false}],"rollers":[{"state":"stop"}],"meters":[{"power":42.4,"is_valid":true},{"power":0,"is_valid":true}]}"#)
        )
        XCTAssertEqual(components, [
            ShellyComponent(index: 0, name: "Pompe", state: .relay(isOn: true, watts: 42.4)),
            ShellyComponent(index: 1, name: nil, state: .relay(isOn: false, watts: nil))
        ])
    }

    func testGen1RollerModeHidesItsRelays() throws {
        let components = ShellyMapper.gen1Components(
            settings: try Fixture.json(#"{"name":"Volet salon","mode":"roller","relays":[{},{}],"rollers":[{}]}"#),
            status: try Fixture.json(#"{"relays":[{"ison":true},{"ison":false}],"rollers":[{"state":"stop","current_pos":90,"positioning":true}]}"#)
        )
        XCTAssertEqual(components, [
            ShellyComponent(index: 0, name: "Volet salon", state: .cover(CoverState(motion: .open, position: 90, canStop: true, canSetPosition: true)))
        ])
    }

    func testRPCComponents() throws {
        let components = ShellyMapper.rpcComponents(
            config: try Fixture.json(#"{"sys":{"device":{"name":"Bureau"}},"switch:0":{"name":null},"light:0":{"name":"Plan de travail"},"cover:0":{"name":"Store"}}"#),
            status: try Fixture.json(#"{"sys":{},"input:0":{"id":0},"switch:0":{"output":true,"apower":8.9},"light:0":{"output":false,"brightness":30},"cover:0":{"state":"closing","current_pos":40,"pos_control":true}}"#)
        )
        XCTAssertEqual(components.map(\.key), ["cover:0", "light:0", "relay:0"])
        XCTAssertEqual(components[2].state, .relay(isOn: true, watts: 8.9))

        let snapshot = ShellyMapper.snapshot(of: LocalDevice(name: "Bureau", host: "10.0.0.5"), components: components, online: true)
        XCTAssertEqual(snapshot.lamps.map(\.name), ["Plan de travail"], "dimmers are lights")
        XCTAssertEqual(Set(snapshot.devices.map(\.kind)), [.cover, .plug])
    }

    func testRequests() {
        XCTAssertEqual(ShellyMapper.request(for: .setPower(true), key: "relay:1", generation: .gen1), ShellyRequest(path: "/relay/1", query: ["turn": "on"]))
        XCTAssertEqual(ShellyMapper.request(for: .setPower(false), key: "relay:0", generation: .rpc), ShellyRequest(path: "/rpc/Switch.Set", query: ["id": "0", "on": "false"]))
        XCTAssertEqual(ShellyMapper.request(for: .setCoverPosition(30), key: "cover:0", generation: .gen1), ShellyRequest(path: "/roller/0", query: ["go": "to_pos", "roller_pos": "30"]))
        XCTAssertEqual(ShellyMapper.request(for: .setCoverPosition(30), key: "cover:0", generation: .rpc), ShellyRequest(path: "/rpc/Cover.GoToPosition", query: ["id": "0", "pos": "30"]))
        XCTAssertNil(ShellyMapper.request(for: .openCover, key: "relay:0", generation: .rpc))
    }

    func testProtectedDeviceIsRefused() async throws {
        let client = ShellyClient(http: LocalHTTPClient(session: StubServer.session { _ in (200, Data(#"{"mac":"AA","gen":2,"auth_en":true}"#.utf8)) }))
        do {
            _ = try await client.generation(host: "10.0.0.5")
            XCTFail("should have thrown")
        } catch {
            XCTAssertEqual(error as? LocalDeviceError, .passwordProtected("10.0.0.5"))
        }
    }

    func testUnpluggedDeviceKeepsItsRowsGreyedOut() async throws {
        let isUp = Flag()
        let session = StubServer.session { request in
            guard isUp.value else { return nil }
            switch request.url?.path {
            case "/shelly": return (200, Data(#"{"mac":"AA","gen":2,"auth_en":false}"#.utf8))
            case "/rpc/Shelly.GetStatus": return (200, Data(#"{"switch:0":{"output":true}}"#.utf8))
            default: return (200, Data("{}".utf8))
            }
        }
        let provider = ShellyProvider(
            client: ShellyClient(http: LocalHTTPClient(session: session)),
            settings: LocalDeviceSettings(devices: [LocalDevice(name: "Prise", host: "10.0.0.5")])
        )
        let up = try await provider.syncHome()
        isUp.value = false
        let down = try await provider.syncHome()
        XCTAssertEqual(up.devices.map(\.online), [true])
        XCTAssertEqual(down.devices.map(\.online), [false])
        XCTAssertEqual(up.devices.map(\.id), down.devices.map(\.id))
    }

    private final class Flag: @unchecked Sendable { var value = true }
}

final class ElgatoTests: XCTestCase {
    func testTemperatureConversion() {
        XCTAssertEqual(ElgatoMapper.mired(fromKelvin: 7000), 143)
        XCTAssertEqual(ElgatoMapper.mired(fromKelvin: 2900), 344)
        XCTAssertEqual(ElgatoMapper.kelvin(fromMired: 143), 7000)
        XCTAssertEqual(ElgatoMapper.kelvin(fromMired: 344), 2900)
    }

    func testCommandBodyAndAnswer() async throws {
        let session = StubServer.session { _ in (200, Data(#"{"numberOfLights":1,"lights":[{"on":1,"brightness":35,"temperature":200}]}"#.utf8)) }
        let provider = ElgatoLightProvider(
            client: ElgatoClient(http: LocalHTTPClient(session: session)),
            settings: LocalDeviceSettings(devices: [LocalDevice(name: "Bureau", host: "10.0.0.9")])
        )
        let lamp = try await provider.setBrightness(deviceId: "10.0.0.9", value: 35)
        XCTAssertEqual(lamp.brightness, 35)
        XCTAssertEqual(lamp.temperature, 5000)
        XCTAssertEqual(StubServer.requests.first?.url?.absoluteString, "http://10.0.0.9:9123/elgato/lights")
        XCTAssertEqual(StubServer.requests.first?.httpMethod, "PUT")
    }

    func testAddressCleanup() {
        XCTAssertEqual(LocalHost.normalize(" http://192.168.1.20/ "), "192.168.1.20")
        XCTAssertEqual(LocalHost.normalize("keylight.local:9123"), "keylight.local")
        XCTAssertNil(LocalHost.normalize("192.168.1.20 & rm"))
        XCTAssertNil(LocalHost.normalize(""))
    }
}
