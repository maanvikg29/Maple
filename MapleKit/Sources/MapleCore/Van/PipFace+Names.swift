import Foundation

extension PipFace {
    /// His named faces (spec §2.3) and his yawn, by the names DEBUG's `-MapleDemoPipFace` takes.
    public static let byName: [String: PipFace] = [
        "asDrawn": .asDrawn, "happy": .happy, "surprised": .surprised, "sleepy": .sleepy, "content": .content,
        "cheeky": .cheeky, "focused": .focused, "oops": .oops, "yawn": .yawn,
    ]
}
