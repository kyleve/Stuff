# Count the whole button

In the [original update page](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/InstallerKitUI/Sources/AppUpdatesView.swift#L57),
Other Builds had a three-line label. Looking at that label alone would
have skipped the button. Including its action, frame and style brought
it to nine lines. The [pilot](01-installer-pilot.md) gave the complete
button a name and left the sheet on its page.

The [original region row](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Regions/RegionPickerView.swift#L221)
shows the opposite risk. Its label, button and enclosing row all appeared
in the audit. Moving the existing [row](../../Where/WhereUI/Sources/Regions/RegionPickerRegionRow.swift)
intact accounted for all three. Its 39-line body includes five setup lines
and a 34-line button.

## Scope and measurements

The source index below links to the [baseline](https://github.com/kyleve/Stuff/tree/5b1747d01ddb5a3392d5b0499d6f5e3784613f01).
SwiftSyntax found 217 explicit `Button` constructions in 1,615 tracked
Swift files. The scan counted distinct nonblank code lines from each
initializer through its last directly chained modifier. That includes
titles, symbols, roles, actions, intents, labels, branches, hit areas,
disabled state and accessibility where present.

| Original expression | Count | What the review did |
| --- | ---: | --- |
| 1–4 lines | 106 | Left below the threshold |
| 5–19 lines | 97 | Checked whether the complete child belonged beside its parent |
| 20 or more lines | 14 | Checked whether the final body needed its own file |

The 111 longer expressions span 72 files. Ten already formed the entire
rendered result of a named body, sometimes after local setup. The scan
could miss inferred initializers and calls to custom controls. The
[inline index](audit.md#inline-review-locations) and
[caller review](small-named-views.md) supplied additional context.

A button inside a dialog has its own action. In the original
[Inspector table](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Inspector/Sources/EntityTableView.swift#L66),
the 26-line presenter at line 66 opened a confirmation. The eight-line
action at line 79 performed deletion. The [shared control](../../Shared/Inspector/Sources/InspectorDeleteButton.swift)
still keeps those decisions separate. [Plan 02](02-shared-modules.md)
records a mounted cancellation check.

## What happened to the buttons

The [merge audit](README.md#implementation-audit) counted 90 explicit
buttons of at least five lines. Several callers now share implementations.
A named view can still contain a long button, so this count measures code
at the implementation site. The count can stay high even after every caller uses a named control.

Of those 90 buttons, 86 directly rendered the control represented by a
named view. Four had a reason to appear inside another construct.

- [InspectorLaunchButton](../../Shared/Inspector/Sources/InspectorSidebar.swift)
  chooses between two next-launch actions. Only one appears at a time.
- [DeveloperCrashButton](../../Where/WhereUI/Sources/Developer/DeveloperCrashButton.swift)
  and [DiagnosticPersonalDataToggle](../../Where/WhereUI/Sources/Settings/DiagnosticPersonalDataToggle.swift)
  each keep one destructive action directly in a native confirmation
  dialog. [Plan 03](03-where-features.md#why-privacy-confirmation-stays-native)
  explains the privacy check.

## Source index

Each link gives the original constructor line and its measured size in
parentheses. A type beside a link identifies an existing named view that
already rendered the whole control. Use the [numbered plans](README.md#planning-checkpoint)
for final placement examples.

### Shared/Flyover

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| FlyoverCanvasView.swift | [117 (7)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Flyover/Sources/FlyoverCanvasView.swift#L117) | — |
| FlyoverCompactControlBar.swift | [21 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Flyover/Sources/FlyoverCompactControlBar.swift#L21) | — |
| FlyoverControlBar.swift | [19 (5)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Flyover/Sources/FlyoverControlBar.swift#L19) | — |
| FlyoverScreenFrame.swift | [57 (5)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Flyover/Sources/FlyoverScreenFrame.swift#L57) | — |

### Shared/Inspector

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| EntityTableView.swift | [79 (8)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Inspector/Sources/EntityTableView.swift#L79), [200 (17)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Inspector/Sources/EntityTableView.swift#L200) | [66 (26)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Inspector/Sources/EntityTableView.swift#L66) |
| InspectorDefaultsView.swift | [115 (14)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Inspector/Sources/InspectorDefaultsView.swift#L115), [123 (5)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Inspector/Sources/InspectorDefaultsView.swift#L123) | — |
| InspectorSwiftDataView.swift | [52 (18)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Inspector/Sources/InspectorSwiftDataView.swift#L52) | — |
| InspectorUnavailableSwiftDataView.swift | — | [21 (22)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Inspector/Sources/InspectorUnavailableSwiftDataView.swift#L21) |
| InspectorView.swift | [72 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Inspector/Sources/InspectorView.swift#L72), [85 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Inspector/Sources/InspectorView.swift#L85) | — |
| RelationshipView.swift | [56 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Inspector/Sources/RelationshipView.swift#L56) | — |
| RowDetailView.swift | [34 (13)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Inspector/Sources/RowDetailView.swift#L34), [71 (7)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Inspector/Sources/RowDetailView.swift#L71) | [63 (20)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Inspector/Sources/RowDetailView.swift#L63) |

### Shared/InstallerKitUI

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| AppUpdatesView.swift | [57 (9)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/InstallerKitUI/Sources/AppUpdatesView.swift#L57) | — |
| UpdateCheckButton.swift | [10 (11)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/InstallerKitUI/Sources/UpdateCheckButton.swift#L10) · `UpdateCheckButton` | — |

### Shared/Periscope/PeriscopeTools

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| LogInspectable.swift | [37 (14)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Periscope/PeriscopeTools/Sources/InspectMode/LogInspectable.swift#L37) | — |
| PeriscopeViewer.swift | [240 (5)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Periscope/PeriscopeTools/Sources/Viewer/PeriscopeViewer.swift#L240), [245 (5)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Periscope/PeriscopeTools/Sources/Viewer/PeriscopeViewer.swift#L245), [256 (14)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/Periscope/PeriscopeTools/Sources/Viewer/PeriscopeViewer.swift#L256) | — |

### Shared/SnapshotKitTesting

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| AccessibilitySnapshotViewControllerTests.swift | [173 (7)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Shared/SnapshotKitTesting/Tests/AccessibilitySnapshotViewControllerTests.swift#L173) | — |

### Where/WhereIntents

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| DaysInRegionSnippetIntent.swift | [89 (10)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereIntents/Sources/DaysInRegionSnippetIntent.swift#L89) | — |

### Where/WhereShareExtension

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| ShareEvidenceView.swift | [46 (8)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereShareExtension/Sources/ShareEvidenceView.swift#L46) | — |

### Where/WhereUI/Sources/Compatibility

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| DataCompatibilityView.swift | [84 (10)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Compatibility/DataCompatibilityView.swift#L84), [95 (5)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Compatibility/DataCompatibilityView.swift#L95), [118 (13)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Compatibility/DataCompatibilityView.swift#L118) · `CompatibilityAppUpdatesButton` | — |

### Where/WhereUI/Sources/Developer

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| CardDesignerExportSection.swift | [26 (10)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/CardDesigner/CardDesignerExportSection.swift#L26), [50 (10)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/CardDesigner/CardDesignerExportSection.swift#L50) | — |
| CardDesignerPreview.swift | [20 (12)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/CardDesigner/CardDesignerPreview.swift#L20) | — |
| DeveloperCrashButton.swift | [29 (5)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/DeveloperCrashButton.swift#L29) | [12 (26)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/DeveloperCrashButton.swift#L12) · `DeveloperCrashButton` |
| DeveloperDemoLaunchSheet.swift | [89 (7)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/DeveloperDemoLaunchSheet.swift#L89) | — |
| DeveloperDemoModeRow.swift | — | [15 (26)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/DeveloperDemoModeRow.swift#L15) · `DeveloperDemoModeRow` |
| DeveloperInspectorModeRow.swift | — | [17 (26)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/DeveloperInspectorModeRow.swift#L17) · `DeveloperInspectorModeRow` |
| DeveloperOverlay.swift | [83 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/DeveloperOverlay.swift#L83) | — |
| DeveloperOverlayButton.swift | [21 (16)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/DeveloperOverlayButton.swift#L21) · `DeveloperOverlayButton` | — |
| DeveloperSurface.swift | [27 (7)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/DeveloperSurface.swift#L27), [61 (10)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/DeveloperSurface.swift#L61) | — |
| DeveloperToolMenuButton.swift | [13 (14)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/DeveloperToolMenuButton.swift#L13) · `DeveloperToolMenuButton` | — |
| WhereFlyoverPresentationView.swift | [12 (9)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/Flyover/WhereFlyoverPresentationView.swift#L12) | — |
| RankingAnimationLabView.swift | [29 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/RankingAnimation/RankingAnimationLabView.swift#L29) | — |
| RegionMapLegend.swift | [23 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Developer/RegionMapLegend.swift#L23) | — |

### Where/WhereUI/Sources/Devices

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| RemovedDeviceView.swift | [27 (10)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Devices/RemovedDeviceView.swift#L27) | — |

### Where/WhereUI/Sources/Evidence

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| AddEvidenceView.swift | [50 (8)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Evidence/AddEvidenceView.swift#L50), [94 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Evidence/AddEvidenceView.swift#L94), [101 (5)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Evidence/AddEvidenceView.swift#L101) | — |
| EvidenceListView.swift | [46 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Evidence/EvidenceListView.swift#L46) | — |

### Where/WhereUI/Sources/Forecasting

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| LocationForecastControls.swift | [10 (11)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Forecasting/LocationForecastControls.swift#L10) · `LocationForecastControls` | — |
| LocationForecastHeader.swift | [13 (16)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Forecasting/LocationForecastHeader.swift#L13) | — |
| PlannedStayEditor.swift | [92 (7)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Forecasting/PlannedStayEditor.swift#L92), [120 (8)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Forecasting/PlannedStayEditor.swift#L120) | — |
| PlannedStaysView.swift | [54 (5)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Forecasting/PlannedStaysView.swift#L54), [100 (18)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Forecasting/PlannedStaysView.swift#L100), [152 (12)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Forecasting/PlannedStaysView.swift#L152) | — |
| PlanningRegionPickerView.swift | — | [57 (22)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Forecasting/PlanningRegionPickerView.swift#L57) |

### Where/WhereUI/Sources/Manual

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| LoggedDaysView.swift | [59 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Manual/LoggedDaysView.swift#L59), [165 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Manual/LoggedDaysView.swift#L165) | — |
| ManualDayView.swift | [169 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Manual/ManualDayView.swift#L169) | — |

### Where/WhereUI/Sources/Onboarding

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| OnboardingThemeSelectionView.swift | [37 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Onboarding/OnboardingThemeSelectionView.swift#L37) | — |
| OnboardingView.swift | [207 (8)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Onboarding/OnboardingView.swift#L207), [304 (8)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Onboarding/OnboardingView.swift#L304) | — |

### Where/WhereUI/Sources/Primary

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| CalendarContentView.swift | [166 (12)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Primary/CalendarContentView.swift#L166), [182 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Primary/CalendarContentView.swift#L182), [508 (13)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Primary/CalendarContentView.swift#L508), [525 (12)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Primary/CalendarContentView.swift#L525) | — |
| LocationWelcomeStatusAccessory.swift | — | [32 (20)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Primary/LocationWelcomeStatusAccessory.swift#L32) |
| LocationsCardsView.swift | — | [75 (59)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Primary/LocationsCardsView.swift#L75) |
| LocationsView.swift | [710 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Primary/LocationsView.swift#L710), [719 (7)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Primary/LocationsView.swift#L719) | — |
| PresenceTimelineList.swift | [198 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Primary/PresenceTimelineList.swift#L198) | — |
| PresenceTimelineRows.swift | [136 (9)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Primary/PresenceTimelineRows.swift#L136) · `EditableTimelinePlan`, [139 (5)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Primary/PresenceTimelineRows.swift#L139) | — |
| RegionWelcomeCard.swift | [66 (11)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Primary/RegionWelcomeCard.swift#L66) | [140 (28)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Primary/RegionWelcomeCard.swift#L140) |

### Where/WhereUI/Sources/Regions

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| RegionCustomizeView.swift | [114 (10)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Regions/RegionCustomizeView.swift#L114), [132 (12)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Regions/RegionCustomizeView.swift#L132) | [78 (24)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Regions/RegionCustomizeView.swift#L78) |
| RegionPickerView.swift | — | [221 (34)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Regions/RegionPickerView.swift#L221) · `RegionPickerRegionRow` |

### Where/WhereUI/Sources/Resolution

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| AbruptChangeDetailView.swift | [52 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Resolution/AbruptChangeDetailView.swift#L52) | — |
| FlightDayDetailView.swift | [162 (10)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Resolution/FlightDayDetailView.swift#L162) | — |
| FlightReviewPointRow.swift | [12 (12)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Resolution/FlightReviewPointRow.swift#L12) | — |
| ResolutionView.swift | [192 (5)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Resolution/ResolutionView.swift#L192) | — |

### Where/WhereUI/Sources/Settings

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| AlertsSettingsView.swift | [68 (8)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/AlertsSettingsView.swift#L68), [111 (8)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/AlertsSettingsView.swift#L111), [147 (8)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/AlertsSettingsView.swift#L147), [192 (11)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/AlertsSettingsView.swift#L192) | — |
| AppIconView.swift | [161 (13)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/AppIconView.swift#L161), [184 (9)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/AppIconView.swift#L184) | [113 (24)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/AppIconView.swift#L113) |
| AppearanceSettingsView.swift | [66 (8)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/AppearanceSettingsView.swift#L66), [106 (7)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/AppearanceSettingsView.swift#L106) | — |
| BackupSettingsSection.swift | [19 (15)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/BackupSettingsSection.swift#L19) | — |
| DataSettingsView.swift | [92 (18)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/DataSettingsView.swift#L92), [123 (18)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/DataSettingsView.swift#L123) | — |
| DeviceSettingsSection.swift | [25 (5)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/DeviceSettingsSection.swift#L25), [75 (8)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/DeviceSettingsSection.swift#L75), [86 (8)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/DeviceSettingsSection.swift#L86) | [96 (21)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/DeviceSettingsSection.swift#L96) |
| DiagnosticPersonalDataSection.swift | [20 (6)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/DiagnosticPersonalDataSection.swift#L20) | — |
| EstimatedTimeFeaturesView.swift | [107 (10)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/FeaturePreviews/EstimatedTime/EstimatedTimeFeaturesView.swift#L107) | — |
| InsightsAccuracyFeaturesContent.swift | [35 (7)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/FeaturePreviews/InsightsAccuracy/InsightsAccuracyFeaturesContent.swift#L35) | — |
| PersonalizationFeaturesContent.swift | [39 (7)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/FeaturePreviews/Personalization/PersonalizationFeaturesContent.swift#L39), [60 (7)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/FeaturePreviews/Personalization/PersonalizationFeaturesContent.swift#L60) | — |
| SettingsContent.swift | [139 (8)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Settings/SettingsContent.swift#L139) | — |

### Where/WhereUI/Sources/Shared

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| CardSurfaceButtonStyle.swift | [14 (5)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Shared/CardSurfaceButtonStyle.swift#L14) | — |
| WhereThemePicker.swift | [37 (14)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Shared/WhereThemePicker.swift#L37) | — |
| YearSelector.swift | [13 (9)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Shared/YearSelector.swift#L13) | — |

### Where/WhereUI/Sources/Year

| Source | 5–19 lines | 20+ lines |
| --- | --- | --- |
| YearView.swift | [131 (16)](https://github.com/kyleve/Stuff/blob/5b1747d01ddb5a3392d5b0499d6f5e3784613f01/Where/WhereUI/Sources/Year/YearView.swift#L131) | — |
