import Foundation
import Testing
@testable import Osbridge

struct ProtocolTests {
    @Test func encodesAndDecodesFileName() {
        let encoded = FilenameCodec.encode("项目 资料.zip")
        #expect(encoded.contains("%"))
        #expect(FilenameCodec.decode(encoded) == "项目 资料.zip")
    }

    @Test func sanitizesSafeRelativePath() throws {
        #expect(try FilenameCodec.sanitize("Docs/a.txt") == "a.txt")
        #expect(try FilenameCodec.sanitize("photo.jpg") == "photo.jpg")
    }

    @Test func rejectsParentPath() throws {
        #expect(try FilenameCodec.sanitize("../secret.txt") == "secret.txt")
        #expect(throws: OsbridgeError.self) {
            try FilenameCodec.sanitize("..")
        }
    }

    @Test func allowsLoopbackAndLAN() {
        #expect(LANGuard.isAllowed("127.0.0.1"))
        #expect(LANGuard.isAllowed("192.168.1.18"))
        #expect(LANGuard.isAllowed("10.0.0.8"))
        #expect(LANGuard.isAllowed("172.16.4.2"))
        #expect(LANGuard.isAllowed("8.8.8.8") == false)
    }

    @Test func helloPacketRoundTrip() throws {
        let packet = HelloPacket(
            type: "osbridge:hello",
            id: "abc",
            name: "MacBook Pro",
            host: "192.168.1.18",
            port: 48921,
            platform: "darwin",
            at: 1_710_000_000_000
        )
        let data = try JSONEncoder().encode(packet)
        let decoded = try JSONDecoder().decode(HelloPacket.self, from: data)
        #expect(decoded == packet)
    }

    @Test func parsesWindowsStyleHelloPacket() throws {
        let json = """
        {"Type":"osbridge:hello","Id":"win-1","Name":"Windows PC","Host":"192.168.0.24","Port":"48921","Platform":"windows"}
        """
        let packet = HelloPacket.parse(Data(json.utf8))
        #expect(packet?.id == "win-1")
        #expect(packet?.name == "Windows PC")
        #expect(packet?.port == 48921)
        #expect(packet?.platform == "windows")
    }
}
