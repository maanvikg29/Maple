import Foundation

/// Pip's limit poses (plan `2026-11-30-pip-alive.md`, "Limit poses"): the art script renders them with its own bend
/// (`pose-<n>-<name>.png`), and the DEBUG bench (`-MapleDemoPipPose`) draws them through the shader, so the two can be
/// laid over each other. Every part a pose doesn't name is at rest. Pure.
public enum PipLimitPoses {
    /// In order, each with the name its render carries.
    public static let all: [(name: String, body: PipBody)] = [
        ("rest", .rest),
        ("head-9", posed { $0.head = -PipLimits.head }),
        ("head+9", posed { $0.head = PipLimits.head }),
        ("chest-4-head-9", posed { $0.chest = -PipLimits.chest; $0.head = -PipLimits.head }),
        ("chest+4-head+9", posed { $0.chest = PipLimits.chest; $0.head = PipLimits.head }),
        ("ears-14", posed { $0.nearEar = -PipLimits.ear; $0.farEar = -PipLimits.ear }),
        ("ears+14", posed { $0.nearEar = PipLimits.ear; $0.farEar = PipLimits.ear }),
        ("limbs-", posed { $0.nearArm = -PipLimits.arm; $0.farArm = -PipLimits.arm; $0.tail = -PipLimits.tail }),
        ("limbs+", posed { $0.nearArm = PipLimits.arm; $0.farArm = PipLimits.arm; $0.tail = PipLimits.tail }),
    ]

    /// Pose `index`; nil outside the table.
    public static func body(_ index: Int) -> PipBody? {
        all.indices.contains(index) ? all[index].body : nil
    }

    private static func posed(_ set: (inout PipBody) -> Void) -> PipBody {
        var body = PipBody.rest
        set(&body)
        return body
    }
}
