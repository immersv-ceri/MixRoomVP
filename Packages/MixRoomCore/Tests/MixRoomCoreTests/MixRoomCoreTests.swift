import Testing
@testable import MixRoomCore

@Test func constantsAreCorrect() {
    #expect(MixRoomConstants.bundleID == "club.themixroom.MixRoomVP")
    #expect(MixRoomConstants.cdnHost == "stream.themixroom.club")
    #expect(!MixRoomConstants.supportedVideoUTIs.isEmpty)
}
