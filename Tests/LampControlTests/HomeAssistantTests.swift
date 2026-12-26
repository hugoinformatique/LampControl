import XCTest
@testable import LampControl

final class HomeAssistantMapperTests: XCTestCase {
    func testLights() throws {
        let white = try XCTUnwrap(HomeAssistantMapper.lamp(from: Fixture.entity("light.ceiling_lights")))
        XCTAssertTrue(white.power)
        XCTAssertEqual(white.brightness, 71) // 180 / 255
        XCTAssertEqual(white.temperature, 2631)
        XCTAssertNil(white.color, "white mode must not show the approximated colour")
        XCTAssertEqual(white.capabilities.temperature?.max, 6535)

        let coloured = try XCTUnwrap(HomeAssistantMapper.lamp(from: Fixture.entity("light.kitchen_lights")))
        XCTAssertEqual(coloured.color, HSVColor(h: 345, s: 750, v: 706))

        let onOff = HomeAssistantEntity(entityID: "light.basic", state: "on", attributes: ["supported_color_modes": .array([.string("onoff")])])
        XCTAssertNil(HomeAssistantMapper.lamp(from: onOff)?.capabilities.brightness)
    }

    func testClimate() throws {
        guard case .climate(let single)? = HomeAssistantMapper.device(from: try Fixture.entity("climate.hvac"))?.state,
              case .climate(let dual)? = HomeAssistantMapper.device(from: try Fixture.entity("climate.ecobee"))?.state else {
            return XCTFail("not a climate")
        }
        XCTAssertEqual(single.mode, .cool)
        XCTAssertEqual(single.targetTemperature, 21)
        XCTAssertEqual(single.currentTemperature, 22)
        XCTAssertFalse(single.usesRange)
        XCTAssertEqual(single.step, 0.5)
        XCTAssertEqual(single.clamped(40), 35)
        XCTAssertEqual(single.clamped(21.3), 21.5)

        XCTAssertTrue(dual.usesRange)
        XCTAssertEqual([dual.targetLow, dual.targetHigh], [21, 24])
    }

    func testVacuumCoverFanAndScenes() throws {
        guard case .vacuum(let vacuum)? = HomeAssistantMapper.device(from: try Fixture.entity("vacuum.demo_vacuum_0_ground_floor"), battery: 80)?.state,
              case .cover(let cover)? = HomeAssistantMapper.device(from: try Fixture.entity("cover.hall_window"))?.state,
              case .cover(let garage)? = HomeAssistantMapper.device(from: try Fixture.entity("cover.garage_door"))?.state,
              case .fan(let fan)? = HomeAssistantMapper.device(from: try Fixture.entity("fan.ceiling_fan"))?.state,
              case .scene(let script)? = HomeAssistantMapper.device(from: try Fixture.entity("script.arrosage_test"))?.state else {
            return XCTFail("wrong kind")
        }
        XCTAssertEqual(vacuum, VacuumState(activity: .docked, battery: 80, canStart: true, canPause: true, canReturn: true))
        XCTAssertEqual(cover, CoverState(motion: .open, position: 10, canStop: true, canSetPosition: true))
        XCTAssertTrue(garage.isGarage)
        XCTAssertFalse(garage.canSetPosition)
        XCTAssertTrue(fan.canSetSpeed)
        XCTAssertTrue(script.isScript)
        XCTAssertNil(HomeAssistantMapper.device(from: HomeAssistantEntity(entityID: "lock.front", state: "locked")))
    }

    func testServiceCalls() {
        func call(_ command: DeviceCommand, _ id: String) -> [String]? {
            HomeAssistantMapper.serviceCall(for: command, entityID: id).map { call in
                ["\(call.domain).\(call.service)"] + call.data.filter { $0.key != "entity_id" }.map { "\($0.key)=\($0.value)" }.sorted()
            }
        }
        XCTAssertEqual(call(.setPower(false), "switch.a"), ["switch.turn_off"])
        XCTAssertEqual(call(.setHVACMode(.heatCool), "climate.a"), ["climate.set_hvac_mode", "hvac_mode=string(\"heat_cool\")"])
        XCTAssertEqual(call(.setTargetTemperature(21.5), "climate.a"), ["climate.set_temperature", "temperature=number(21.5)"])
        XCTAssertEqual(call(.returnToBase, "vacuum.a"), ["vacuum.return_to_base"])
        XCTAssertEqual(call(.setCoverPosition(140), "cover.a"), ["cover.set_cover_position", "position=number(100.0)"])
        XCTAssertEqual(call(.activate, "script.a"), ["script.turn_on"])
        XCTAssertNil(call(.openCover, "vacuum.a"), "a command must never reach another kind of device")
    }
}

final class HomeAssistantAddressTests: XCTestCase {
    func testNormalize() {
        func origin(_ raw: String) -> String? { HomeAssistantURL.normalize(raw)?.absoluteString }
        XCTAssertEqual(origin(" homeassistant.local:8123 "), "http://homeassistant.local:8123")
        XCTAssertEqual(origin("192.168.1.10:8123/lovelace/0"), "http://192.168.1.10:8123")
        XCTAssertEqual(origin("maison.example.com"), "https://maison.example.com", "never send the token in clear over the internet by default")
        XCTAssertEqual(origin("HTTP://nas:8123"), "http://nas:8123")
        XCTAssertNil(origin("ftp://nas"))
        XCTAssertNil(origin("https://user:pass@nas"))
        XCTAssertNil(origin("  "))
        XCTAssertEqual(
            HomeAssistantURL.webSocket(for: URL(string: "https://maison.example.com")!)?.absoluteString,
            "wss://maison.example.com/api/websocket"
        )
    }

    func testTokenNeverFollowsRedirectsElsewhere() {
        func allows(_ from: String, _ to: String) -> Bool { SameHostRedirects.allows(from: URL(string: from), to: URL(string: to)) }
        XCTAssertTrue(allows("http://ha.local/api/states", "https://ha.local/api/states"))
        XCTAssertFalse(allows("https://ha.local/api/states", "https://evil.example/api/states"))
        XCTAssertFalse(allows("https://ha.local/api/states", "http://ha.local/api/states"))
    }
}

final class HomeAssistantProviderTests: XCTestCase {
    private func makeProvider(_ ids: [String], _ handler: @escaping (URLRequest) -> StubServer.Answer?) -> HomeAssistantProvider {
        HomeAssistantProvider(
            client: HomeAssistantClient(baseURL: URL(string: "http://ha.local:8123")!, token: "secret", session: StubServer.session(handler)),
            entityIDs: ids
        )
    }

    private func answer(states: Data) -> (URLRequest) -> StubServer.Answer? {
        { $0.url?.path == "/api/config" ? (200, Data(#"{"unit_system":{"temperature":"°C"}}"#.utf8)) : (200, states) }
    }

    func testSyncOnlyKeepsSelectedEntities() async throws {
        let provider = makeProvider(["light.bed_light", "climate.hvac", "switch.gone"], answer(states: try Fixture.statesData()))
        let snapshot = try await provider.syncHome()
        XCTAssertEqual(snapshot.lamps.map(\.nativeID), ["light.bed_light"])
        XCTAssertEqual(snapshot.devices.map(\.nativeID), ["climate.hvac"])
        XCTAssertEqual(StubServer.requests.map { $0.value(forHTTPHeaderField: "Authorization") }, ["Bearer secret", "Bearer secret"])
    }

    func testLightKeepsItsBrightnessWhenTurnedOff() async throws {
        let provider = makeProvider(["light.ceiling_lights"], answer(states: try Fixture.statesData()))
        _ = try await provider.syncHome()
        var off = try Fixture.entity("light.ceiling_lights")
        off.state = "off"
        off.attributes["brightness"] = .null
        guard case .lamp(let lamp)? = await provider.apply(off) else { return XCTFail("no update") }
        XCTAssertFalse(lamp.power)
        XCTAssertEqual(lamp.brightness, 71)
    }

    func testVacuumBatteryComesFromItsSensor() async throws {
        let id = "vacuum.demo_vacuum_0_ground_floor"
        let provider = makeProvider([id], answer(states: try Fixture.statesData()))
        _ = try await provider.syncHome()
        await provider.setBatterySensors([id: "sensor.vacuum_battery"])
        guard case .device(let device)? = await provider.apply(HomeAssistantEntity(entityID: "sensor.vacuum_battery", state: "57")),
              case .vacuum(let vacuum) = device.state else { return XCTFail("no update") }
        XCTAssertEqual(vacuum.battery, 57)
        let ignored = await provider.apply(try Fixture.entity("switch.ac"))
        XCTAssertNil(ignored, "entities that were not picked stay out")
    }

    func testErrorsAreExplained() async throws {
        func failure(_ status: Int, _ body: String) async -> HomeAssistantError? {
            let client = HomeAssistantClient(baseURL: URL(string: "http://ha.local")!, token: "x", session: StubServer.session { _ in (status, Data(body.utf8)) })
            do { _ = try await client.states(); return nil } catch { return error as? HomeAssistantError }
        }
        let unauthorized = await failure(401, "401: Unauthorized")
        let html = await failure(200, "<html>login</html>")
        let refused = await failure(400, #"{"message":"Accepted range is 7 to 35"}"#)
        let down = await failure(502, "")
        XCTAssertEqual(unauthorized, .unauthorized)
        XCTAssertEqual(html, .notHomeAssistant)
        XCTAssertEqual(refused, .rejected("Accepted range is 7 to 35"))
        XCTAssertEqual(down, .server(502))
    }
}
