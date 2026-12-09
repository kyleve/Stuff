import Testing
import WhereCore
import WherePresentation

struct EvidenceKindPresentationTests {
    @Test func evidenceKindDisplayNamesResolve() {
        #expect(EvidenceKind.planeTicket.displayName == "Plane ticket")
        #expect(EvidenceKind.boardingPass.displayName == "Boarding pass")
        #expect(EvidenceKind.email.displayName == "Email")
        #expect(EvidenceKind.other("Ferry ticket").displayName == "Ferry ticket")
        #expect(EvidenceKind.other(nil).displayName == "Other")
    }
}
