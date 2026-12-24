import Foundation
import Testing
@testable import Osbridge

struct ChatMessageTests {
    @Test func decodesLegacyBroadcastMessages() throws {
        let json = """
        [{"id":"msg-1","senderId":"mac-1","senderName":"Mac","text":"hello","sentAt":0,"isLocal":false,"status":"sent"}]
        """
        let messages = try JSONDecoder().decode([ChatMessage].self, from: Data(json.utf8))
        #expect(messages.count == 1)
        #expect(messages[0].conversationId == ChatConversation.broadcastId)
        #expect(messages[0].isDirect == false)
    }

    @Test func groupsDirectMessagesByPeer() {
        let outgoing = ChatMessage(
            id: "1",
            senderId: "mac-1",
            senderName: "Mac",
            text: "hi",
            sentAt: Date(),
            isLocal: true,
            status: .sent,
            recipientId: "win-1",
            recipientName: "Windows PC"
        )
        let incoming = ChatMessage(
            id: "2",
            senderId: "win-1",
            senderName: "Windows PC",
            text: "😀",
            sentAt: Date(),
            isLocal: false,
            status: .sent,
            recipientId: "mac-1",
            recipientName: "Mac"
        )
        #expect(outgoing.conversationId == "win-1")
        #expect(incoming.conversationId == "win-1")
    }
}
