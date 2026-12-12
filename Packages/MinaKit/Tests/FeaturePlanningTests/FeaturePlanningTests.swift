import Testing

@testable import FeaturePlanning

@Test func hoursAreRoundedToHalves() {
    #expect(CapacityHeader.hours(45) == "45 min")
    #expect(CapacityHeader.hours(300) == "5 h")
    #expect(CapacityHeader.hours(210) == "3½ h")
    #expect(CapacityHeader.hours(290) == "5 h")
}
