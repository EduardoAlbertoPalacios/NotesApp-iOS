import Testing

@testable import Domain

struct TrashRetentionTests {
    @Test("given the retention options when listing them then follow the order of the sheet (RF-49)")
    func order() {
        #expect(TrashRetention.allCases == [.days7, .days30, .days90, .never])
    }

    @Test(
        "given a retention when reading its days then returns them, or nil for never",
        arguments: zip(TrashRetention.allCases, [7, 30, 90, nil])
    )
    func days(retention: TrashRetention, expected: Int?) {
        #expect(retention.days == expected)
    }

    @Test(
        "given a retention when reading its raw value then keeps the stored text",
        arguments: zip(TrashRetention.allCases, ["days7", "days30", "days90", "never"])
    )
    func rawValue(retention: TrashRetention, expected: String) {
        #expect(retention.rawValue == expected)
    }
}
