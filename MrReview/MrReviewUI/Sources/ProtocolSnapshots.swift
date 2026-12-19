#if DEBUG
    import MrReviewAPI
    import SnapshotKit
    import SwiftUI

    enum ProtocolSnapshots: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            SnapshotCase(name: "RecordedState", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            )) {
                NavigationStack {
                    List {
                        Section("Recorded execution") {
                            if let run {
                                let playback = recordedState(run)
                                TraceControls(playback: playback)
                            }
                        }
                    }
                    .navigationTitle("Protocol")
                }.reviewRoot()
            }
        }

        @MainActor private static func recordedState(_ run: ProtocolRun) -> ProtocolPlayback {
            let playback = ProtocolPlayback(run: run, revision: "example")
            playback.move(to: 1)
            return playback
        }

        private static let run = try? JSONDecoder().decode(ProtocolRun.self, from: Data(#"""
        {
          "name": "Worker claims a job", "config": "Worker.cfg", "outcome": "witness",
          "expected": "fail", "property": "JobClaimed", "matchedExpectation": true, "logSHA256": "example",
          "steps": [
            {"number": 1, "action": "Init", "values": {"job": "ready"}, "changed": ["job"], "stuttering": false},
            {"number": 2, "action": "Claim", "actor": "worker-1", "values": {"job": "claimed"}, "changed": ["job"], "stuttering": false},
            {"number": 3, "action": "Finish", "actor": "worker-1", "values": {"job": "done"}, "changed": ["job"], "stuttering": false}
          ]
        }
        """#.utf8))
    }

    #Preview { ProtocolSnapshots.snapshotPreviews }
#endif
