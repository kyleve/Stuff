import Testing
import WhereCore
import WherePresentation

struct RegionSymbolPresentationTests {
    @Test func everyPersistedSymbolMapsToTheSameSFSymbolName() {
        for symbol in RegionSymbol.allCases {
            #expect(symbol.sfSymbol.rawValue == symbol.rawValue)
        }
    }
}
