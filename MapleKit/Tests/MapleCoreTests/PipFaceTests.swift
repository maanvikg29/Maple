import Foundation
import Testing
@testable import MapleCore

@Suite("Pip's faces: each eye, his mouth and what else shows, made into the faces the owner approved")
struct PipFaceTests {
    @Test("As drawn changes nothing: eyes open, his own mouth, no brows, blush or sweat")
    func asDrawn() {
        let face = PipFace.asDrawn
        #expect(face.near == .open && face.far == .open && face.mouth == .own)
        #expect(face.brows == nil && !face.blush && !face.sweat)
        #expect(face == PipFace())
    }

    @Test("The named faces are the sheet's: eyes, mouth and extras as approved")
    func named() {
        #expect(PipFace.happy == PipFace(near: .happy, far: .happy, mouth: .smile, blush: true))
        #expect(PipFace.surprised == PipFace(near: .wide, far: .wide, mouth: .oh))
        #expect(PipFace.sleepy == PipFace(near: .half, far: .half))
        #expect(PipFace.content == PipFace(near: .soft, far: .soft))
        #expect(PipFace.cheeky == PipFace(near: .happy, far: .open, mouth: .tongueOut))
        #expect(PipFace.focused == PipFace(mouth: .tongueSide, brows: .focused))
        #expect(PipFace.oops == PipFace(mouth: .wobble, brows: .worried, sweat: true))
        #expect(PipFace.yawn == PipFace(near: .happy, far: .happy, mouth: .oh))
    }

    @Test("Open, wide and half-closed eyes are open; ^ and ∪ are closed")
    func openness() {
        #expect([PipFace.Eye.open, .wide, .half].allSatisfy { $0.isOpen })
        #expect(![PipFace.Eye.happy, .soft].contains { $0.isOpen })
        #expect(PipFace.asDrawn.eyesOpen && PipFace.surprised.eyesOpen && PipFace.sleepy.eyesOpen)
        #expect(PipFace.content.eyesClosed && PipFace.happy.eyesClosed)
        // A wink is neither.
        #expect(!PipFace.cheeky.eyesOpen && !PipFace.cheeky.eyesClosed)
    }

    @Test("A blink closes both eyes soft and keeps everything else")
    func blinking() {
        #expect(PipFace.asDrawn.blinking == .content)
        let focused = PipFace.focused.blinking
        #expect(focused.near == .soft && focused.far == .soft)
        #expect(focused.mouth == .tongueSide && focused.brows == .focused)
        #expect(PipFace.oops.blinking.sweat)
    }

    @Test("A still face is all one face; a dissolve shows the face it's going to from halfway")
    func mix() {
        let still = PipFaceMix.still(.happy)
        #expect(still.from == .happy && still.to == .happy && still.amount == 1 && still.main == .happy)
        let half = PipFaceMix(from: .asDrawn, to: .surprised, amount: 0.49)
        #expect(half.main == .asDrawn)
        #expect(PipFaceMix(from: .asDrawn, to: .surprised, amount: 0.5).main == .surprised)
    }

    @Test("The amount stays between 0 and 1, and an odd one finishes the dissolve")
    func mixClamped() {
        #expect(PipFaceMix(from: .asDrawn, to: .oops, amount: -2).amount == 0)
        #expect(PipFaceMix(from: .asDrawn, to: .oops, amount: 7).amount == 1)
        #expect(PipFaceMix(from: .asDrawn, to: .oops, amount: .nan).amount == 1)
        #expect(PipFaceMix(from: .asDrawn, to: .oops, amount: .infinity).main == .oops)
    }
}
