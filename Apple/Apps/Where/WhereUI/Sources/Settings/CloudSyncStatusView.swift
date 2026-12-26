import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore

struct CloudSyncStatusDestination: View {
    let session: WhereSession
    let focus: SettingsFocus?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        // An account change revokes admission. The replacement session owns a new
        // account check and can never display the old store's observations.
        if session.scope.compatibilityEvents.isAdmitted {
            ObservableHostingView {
                CloudSyncStatusModel(reader: session.services.cloudSync?.account)
            } content: { model in
                let activity = session.services.cloudSync?.activity
                CloudSyncStatusView(
                    account: model.account,
                    storage: session.syncsWithICloud ? .cloud(activity) : .local,
                    focus: focus,
                )
                .task(id: scenePhase) {
                    if scenePhase == .active {
                        await model.refresh()
                    }
                }
            }
            .id(session.id)
        }
    }
}

struct CloudSyncStatusView: View {
    enum Storage {
        case local
        case cloud(CloudSyncActivity?)
    }

    let account: CloudSyncStatusModel.Account
    let storage: Storage
    var focus: SettingsFocus?

    var body: some View {
        SettingsFocusScope(focus: focus) {
            Form {
                Section(String(localized: .settingsSyncAccountHeader)) {
                    CloudSyncRow(item: .account, status: account.status)
                    CloudSyncRow(item: .storage, status: storage.status)
                }

                Section {
                    CloudSyncRow(item: .download, status: storage.transfer(\.download))
                    CloudSyncRow(item: .upload, status: storage.transfer(\.upload))
                } header: {
                    Text(.settingsSyncActivityHeader)
                } footer: {
                    Text(footer)
                }
            }
            .whereFormRoot()
        }
        .navigationTitle(Self.destination.rowTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var footer: LocalizedStringResource {
        switch storage {
            case .local:
                if case .notConfigured = account {
                    return .settingsSyncFooterBuild
                }
                return .settingsSyncFooterLocal
            case .cloud(nil): return .settingsSyncFooterUnavailable
            case .cloud(.some): return .settingsSyncFooterSession
        }
    }
}

extension CloudSyncStatusView: SettingsSection {
    static var destination: SettingsDestination {
        .cloudSyncStatus
    }

    enum Item: SettingsItem {
        case account
        case storage
        case download
        case upload

        var title: String {
            switch self {
                case .account: String(localized: .settingsSyncAccountTitle)
                case .storage: String(localized: .settingsSyncStorageTitle)
                case .download: String(localized: .settingsSyncDownloadTitle)
                case .upload: String(localized: .settingsSyncUploadTitle)
            }
        }

        var keywords: [String] {
            switch self {
                case .account: splitKeywords(String(localized: .settingsSyncAccountKeywords))
                case .storage: splitKeywords(String(localized: .settingsSyncStorageKeywords))
                case .download: splitKeywords(String(localized: .settingsSyncDownloadKeywords))
                case .upload: splitKeywords(String(localized: .settingsSyncUploadKeywords))
            }
        }

        fileprivate var symbol: SFSymbol {
            switch self {
                case .account: .personIcloud
                case .storage: .externaldrive
                case .download: .icloudAndArrowDown
                case .upload: .icloudAndArrowUp
            }
        }
    }
}

private struct CloudSyncRow: View {
    let item: CloudSyncStatusView.Item
    let status: CloudSyncRowStatus

    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        CloudSyncRowContent(item: item, status: status, layout: stylesheet.settings.syncRowLayout)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.title)
            .accessibilityValue(status.value)
            .settingsRow(item)
    }
}

private struct CloudSyncRowContent: View {
    let item: CloudSyncStatusView.Item
    let status: CloudSyncRowStatus
    let layout: WhereStylesheet.ContentLayout

    var body: some View {
        let copy = CloudSyncRowText(title: item.title, value: status.value)
        switch layout {
            case .inline:
                HStack {
                    Label { copy } icon: { Image(systemSymbol: item.symbol).foregroundStyle(.tint) }
                    Spacer()
                    CloudSyncIndicator(status: status)
                }
            case .stacked:
                VStack(alignment: .leading) {
                    CloudSyncRowIcons(item: item, status: status)
                    copy
                }
        }
    }
}

private struct CloudSyncRowIcons: View {
    let item: CloudSyncStatusView.Item
    let status: CloudSyncRowStatus

    var body: some View {
        HStack {
            Image(systemSymbol: item.symbol).foregroundStyle(.tint)
            Spacer()
            CloudSyncIndicator(status: status)
        }
    }
}

private struct CloudSyncRowText: View {
    let title: String
    let value: LocalizedStringResource

    var body: some View {
        VStack(alignment: .leading) {
            Text(title)
            Text(value)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

private struct CloudSyncIndicator: View {
    let status: CloudSyncRowStatus

    var body: some View {
        switch status {
            case .success: Image(systemSymbol: .checkmarkCircleFill).foregroundStyle(.green)
            case .attention:
                Image(systemSymbol: .exclamationmarkTriangleFill).foregroundStyle(.orange)
            case .pending: Image(systemSymbol: .clock).foregroundStyle(.tint)
            case .idle: Image(systemSymbol: .minusCircle).foregroundStyle(.secondary)
        }
    }
}

private enum CloudSyncRowStatus {
    case success(LocalizedStringResource)
    case attention(LocalizedStringResource)
    case pending(LocalizedStringResource)
    case idle(LocalizedStringResource)

    var value: LocalizedStringResource {
        switch self {
            case let .success(value), let .attention(value), let .pending(value), let .idle(value):
                value
        }
    }
}

extension CloudSyncStatusModel.Account {
    fileprivate var status: CloudSyncRowStatus {
        switch self {
            case .notConfigured: .idle(.settingsSyncAccountLocal)
            case .checking: .pending(.settingsSyncAccountChecking)
            case .checked(.available): .success(.settingsSyncAccountAvailable)
            case .checked(.signedOut): .idle(.settingsSyncAccountSignedOut)
            case .checked(.restricted): .attention(.settingsSyncAccountRestricted)
            case .checked(.temporarilyUnavailable): .attention(.settingsSyncAccountTemporary)
            case .checked(.unknown), .failed: .attention(.settingsSyncAccountUnknown)
        }
    }
}

extension CloudSyncStatusView.Storage {
    fileprivate var status: CloudSyncRowStatus {
        switch self {
            case .local: .idle(.settingsSyncStorageLocal)
            case .cloud: .success(.settingsSyncStorageCloud)
        }
    }

    fileprivate func transfer(_ direction: KeyPath<CloudSyncActivity, CloudSyncActivity.Attempt?>)
        -> CloudSyncRowStatus
    {
        switch self {
            case .local: .idle(.settingsSyncActivityOff)
            case .cloud(nil): .idle(.settingsSyncActivityUnavailable)
            case let .cloud(.some(activity)):
                switch activity[keyPath: direction] {
                    case nil: .idle(.settingsSyncActivityNone)
                    case let .started(date):
                        .pending(.settingsSyncActivityStarted(WhereFormat.syncTime(date)))
                    case let .completed(date):
                        .success(.settingsSyncActivityCompleted(WhereFormat.syncTime(date)))
                    case let .failed(date, error):
                        .attention(WhereFormat.syncFailure(date, error: error))
                }
        }
    }
}

#if DEBUG
    extension CloudSyncStatusView: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            statusSnapshot(
                "Transfers",
                account: .checked(.available),
                storage: .cloud(.init(
                    download: .completed(PreviewSupport.referenceNow),
                    upload: .started(PreviewSupport.referenceNow.addingTimeInterval(45)),
                )),
                configurations: .fullContentPhoneLightDarkWithAX5AndAnnotations + [
                    .init(device: .iPadFullContent),
                ],
            )
            statusSnapshot(
                "FailedUpload",
                account: .checked(.temporarilyUnavailable),
                storage: .cloud(.init(
                    download: nil,
                    upload: .failed(PreviewSupport.referenceNow, URLError(.timedOut)),
                )),
                configurations: [
                    .init(device: .iPhoneFullContent),
                    .init(
                        colorScheme: .dark,
                        dynamicType: .accessibility5,
                        device: .iPhoneFullContent,
                    ),
                ],
            )
            statusSnapshot(
                "LocalBuild",
                account: .notConfigured,
                storage: .local,
                configurations: [.init(device: .iPhoneFullContent)],
            )
            statusSnapshot(
                "SignedInAfterLaunch",
                account: .checked(.available),
                storage: .local,
                configurations: [.init(device: .iPhoneFullContent)],
            )
        }

        private static func statusSnapshot(
            _ name: String,
            account: CloudSyncStatusModel.Account,
            storage: Storage,
            configurations: [SnapshotConfiguration],
        ) -> SnapshotCase {
            whereSnapshot(
                name: name,
                configurations: configurations,
                measurementReadiness: .immediate,
            ) {
                NavigationStack {
                    CloudSyncStatusView(account: account, storage: storage)
                }
            }
        }
    }

    #Preview { CloudSyncStatusView.snapshotPreviews }

    extension CloudSyncStatusView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData.snapshots(
            CloudSyncStatusView.self,
            title: destination.rowTitle,
        )
    }
#endif
