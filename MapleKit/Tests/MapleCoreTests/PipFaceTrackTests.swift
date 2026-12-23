import Foundation
import Testing
@testable import MapleCore

@Suite("Pip's faces over time: quick dissolves, eye changes inside a blink, and blinks every few seconds")
struct PipFaceTrackTests {
    @Test("Before its first key, and with one key, a track shows that face; with none, his own")
    func holding() {
        let track = PipFaceTrack([(time: 1, face: .surprised)])
        #expect(track.mix(at: 0) == .still(.surprised))
        #expect(track.mix(at: 5) == .still(.surprised))
        #expect(PipFaceTrack([]).mix(at: 2) == .still(.asDrawn))
        #expect(track.mix(at: .nan) == .still(.surprised))
    }

    @Test("A mouth change dissolves over a tenth of a second")
    func dissolve() {
        let track = PipFaceTrack([(time: 0, face: .asDrawn), (time: 2, face: .focused)])
        #expect(track.mix(at: 1.99) == .still(.asDrawn))
        let middle = track.mix(at: 2.05)
        #expect(middle.from == .asDrawn && middle.to == .focused && abs(middle.amount - 0.5) < 1e-9)
        #expect(track.mix(at: 2.1) == .still(.focused))
        #expect(track.changes == [2])
    }

    @Test("Between open kinds of eyes the change happens inside a blink")
    func eyeChangeBlinks() {
        let track = PipFaceTrack([(time: 0, face: .asDrawn), (time: 1, face: .surprised)])
        let closing = track.mix(at: 1.0)
        #expect(closing.main.eyesClosed)
        let mid = track.mix(at: 1.05)
        #expect(mid.from.eyesClosed && mid.to.eyesClosed)
        #expect(mid.from.mouth == .own && mid.to.mouth == .oh)
        #expect(track.mix(at: 1.11).main == PipFace.surprised.blinking)
        #expect(track.mix(at: 1.13) == .still(.surprised))
    }

    @Test("Into and out of closed eyes, the face dissolves without a blink")
    func closedDissolves() {
        let track = PipFaceTrack([(time: 0, face: .asDrawn), (time: 1, face: .happy), (time: 3, face: .asDrawn)])
        let into = track.mix(at: 1.05)
        #expect(into.from == .asDrawn && into.to == .happy && abs(into.amount - 0.5) < 1e-9)
        let out = track.mix(at: 3.05)
        #expect(out.from == .happy && out.to == .asDrawn && abs(out.amount - 0.5) < 1e-9)
        #expect(track.changes == [1, 3])
    }

    @Test("A key that repeats the face before it changes nothing")
    func repeatKey() {
        let track = PipFaceTrack([(time: 0, face: .happy), (time: 1, face: .happy)])
        #expect(track.mix(at: 1.05) == .still(.happy))
        #expect(track.changes.isEmpty)
    }

    @Test("Blinks come 3 to 6 seconds apart, and each lasts 0.12 s")
    func blinkRhythm() {
        let step = 1.0 / 240
        var starts: [Double] = []
        var lengths: [Double] = []
        var since: Double?
        for index in 0 ..< Int(90 / step) {
            let t = Double(index) * step
            let shut = PipBlink.isClosed(at: t)
            if shut, since == nil { since = t; starts.append(t) }
            if !shut, let began = since { lengths.append(t - began); since = nil }
        }
        #expect(starts.count >= 14)
        for (a, b) in zip(starts, starts.dropFirst()) {
            #expect(b - a >= 3 - 0.01 && b - a <= 6 + 0.01)
        }
        #expect(lengths.allSatisfy { abs($0 - PipBlink.length) <= 0.01 })
    }

    @Test("No regular blink lands within 0.3 s of a face change")
    func blinkAvoidsChanges() {
        let step = 1.0 / 240
        let start = stride(from: 0.0, through: 10, by: step).first { PipBlink.isClosed(at: $0) }!
        #expect(!PipBlink.isClosed(at: start + 0.05, avoiding: [start + 0.2]))
        #expect(!PipBlink.isClosed(at: start + 0.05, avoiding: [start - 0.25]))
        #expect(PipBlink.isClosed(at: start + 0.05, avoiding: [start + 0.6]))
    }

    @Test("A blink closes open eyes only, and never in the middle of a dissolve")
    func applied() {
        let step = 1.0 / 240
        let shut = stride(from: 0.0, through: 10, by: step).first { PipBlink.isClosed(at: $0) }! + 0.01
        #expect(PipBlink.applied(to: .still(.focused), at: shut) == .still(PipFace.focused.blinking))
        #expect(PipBlink.applied(to: .still(.happy), at: shut) == .still(.happy))
        #expect(PipBlink.applied(to: .still(.cheeky), at: shut) == .still(.cheeky))
        let dissolving = PipFaceMix(from: .asDrawn, to: .focused, amount: 0.4)
        #expect(PipBlink.applied(to: dissolving, at: shut) == dissolving)
        #expect(PipBlink.applied(to: .still(.focused), at: shut + 1) == .still(.focused))
    }

    @Test("Blinks keep coming however long the phone has been on")
    func lateBlinks() {
        let late = 8.6e8
        let found = stride(from: late, through: late + 7, by: 1.0 / 240).contains { PipBlink.isClosed(at: $0) }
        #expect(found)
        #expect(!PipBlink.isClosed(at: .nan) && !PipBlink.isClosed(at: .infinity))
    }
}
