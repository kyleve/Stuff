#if DEBUG
    import SnapshotKit
    import SwiftUI

    /// Keep this probe in WhereUI so the snapshot test reads the capture flag
    /// through the same module as the map, clock, and motion stand-ins.
    struct SnapshotCaptureFlagProbe: View {
        @Environment(\.isCapturingSnapshot) private var isCapturingSnapshot

        var body: some View {
            isCapturingSnapshot ? Color.green : Color.red
        }
    }

    #Preview {
        SnapshotCaptureFlagProbe()
            .frame(width: 100, height: 100)
    }
#endif
