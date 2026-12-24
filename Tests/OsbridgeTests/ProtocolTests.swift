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

    @Test func chatPacketRoundTrip() throws {
        let packet = ChatPacket(
            type: "osbridge:chat",
            id: "msg-1",
            senderId: "mac-1",
            senderName: "MacBook Pro",
            text: "你好，聊天室",
            at: 1_710_000_000_000
        )
        let data = try JSONEncoder().encode(packet)
        let decoded = ChatPacket.parse(data)
        #expect(decoded == packet)
        #expect(decoded?.recipientId == nil)
    }

    @Test func parsesDirectChatPacketAndEmoji() {
        let json = """
        {"type":"osbridge:chat","id":"dm-1","senderId":"mac-1","senderName":"MacBook Pro","text":"你好 😀","at":1710000000000,"recipientId":"win-1"}
        """
        let packet = ChatPacket.parse(Data(json.utf8))
        #expect(packet?.isDirect == true)
        #expect(packet?.recipientId == "win-1")
        #expect(packet?.text == "你好 😀")
    }

    @Test func parsesWindowsStyleDirectChatPacket() {
        let json = """
        {"Type":"chat","Id":"win-dm","SenderId":"win-1","SenderName":"Windows PC","Text":"👍","At":"1710000000000","RecipientId":"mac-1"}
        """
        let packet = ChatPacket.parse(Data(json.utf8))
        #expect(packet?.recipientId == "mac-1")
        #expect(packet?.text == "👍")
    }

    @Test func parsesWindowsStyleChatPacket() {
        let json = """
        {"Type":"chat","Id":"win-msg","SenderId":"win-1","SenderName":"Windows PC","Text":"hello from windows","At":"1710000000000"}
        """
        let packet = ChatPacket.parse(Data(json.utf8))
        #expect(packet?.id == "win-msg")
        #expect(packet?.senderId == "win-1")
        #expect(packet?.text == "hello from windows")
        #expect(packet?.type == "osbridge:chat")
    }

    @Test func fileSizeLimitAllowsUpToEightGigabytes() {
        #expect(OsbridgeProtocol.maxFileBytes == 8 * 1024 * 1024 * 1024)
        #expect(OsbridgeProtocol.isFileSizeAllowed(0))
        #expect(OsbridgeProtocol.isFileSizeAllowed(OsbridgeProtocol.maxFileBytes))
        #expect(OsbridgeProtocol.isFileSizeAllowed(OsbridgeProtocol.maxFileBytes + 1) == false)
        #expect(OsbridgeProtocol.isFileSizeAllowed(-1) == false)
    }

    @Test func rejectsEmptyChatPacket() {
        let json = """
        {"type":"osbridge:chat","id":"msg-2","senderId":"mac-1","senderName":"Mac","text":"   ","at":1}
        """
        #expect(ChatPacket.parse(Data(json.utf8)) == nil)
    }

    @Test func skipsTunnelAndFakeIPAddresses() {
        #expect(LocalNetwork.isUsableLANAddress(interfaceName: "en0", address: "192.168.1.55"))
        #expect(LocalNetwork.isUsableLANAddress(interfaceName: "utun4", address: "198.18.0.1") == false)
        #expect(LocalNetwork.isUsableLANAddress(interfaceName: "awdl0", address: "192.168.1.55") == false)
        #expect(LocalNetwork.isUsableLANAddress(interfaceName: "en0", address: "169.254.1.1") == false)
        #expect(LocalNetwork.isUsableLANAddress(interfaceName: "en0", address: "198.18.0.1") == false)
    }

    @Test func ipv4AddressesReturnsPromptly() {
        let started = Date()
        let addresses = LocalNetwork.ipv4Addresses()
        #expect(Date().timeIntervalSince(started) < 1)
        #expect(addresses.contains(where: { $0.hasPrefix("198.18.") || $0.hasPrefix("198.19.") }) == false)
        #expect(LocalNetwork.primaryIPv4().isEmpty == false)
    }
}
