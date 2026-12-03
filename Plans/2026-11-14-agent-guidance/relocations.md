# Guidance relocation map

Use this record to answer “Where did this rule go when we split the instructions?” For example, the old root section on running tests first moved to `test-contract.md`. [Plan 05](05-deduplication.md#retained-owners) later folded it into the [testing skill](../../.agents/skills/running-tests/SKILL.md). Searching only for the intermediate filename would miss the rule.

The tables group the 128 moves in [01](01-guidance.md) by original file. Each heading links to the source at `b629d56ac`. Line numbers identify the complete section or bullet behind each short label. The last entry covers a separate [move during integration](#main-integration).

The extraction compared each block with its **first destination** in `2df3ec197` after adapting links. It preserved the requirements and replaced the old navigation with task-specific directions. Later edits, including [07](07-loaded-duplication.md), changed wording and ownership again. For current work, start with the [repository contract](../../AGENTS.md).

The SHA-256 values identify original text, so a later edit to a destination does not invalidate this record. During the December review we matched all 128 digests below to the indicated source lines, including their final newline. The integration entry uses a different newline convention.

## [AGENTS.md](https://github.com/kyleve/Stuff/blob/b629d56ac44a3f2a5ea59c3d6ae9cd5401f37674/AGENTS.md)

| Source lines | Subject | First destination | Original SHA-256 |
| --- | --- | --- | --- |
| 22–119 | Build system | `.agents/references/build-system.md` | `84bdbbbb08cb97b235603668c6dd4bebcfac35135e85a43216b9b13aaee72ccd` |
| 135–155 | Attribution | `.agents/references/build-system.md` | `890df4210dd6955d1a607954304407ccb8cf84b1cf7d63e0ed34c4a6132fe199` |
| 156–173 | Architecture lint | `.agents/references/build-system.md` | `24c953ffbec1c8d6585fcbb78354ce3aa6c47cc7a4eb02dcdfb3bf69d2c4ef6e` |
| 174–213 | Agent instructions sync | `.agents/references/agent-maintenance.md` | `64f330576dcbde4526db6ea6f3dbc14e325184146a78830ae63443804dad0f3d` |
| 214–256 | Targets | `.agents/references/targets.md` | `dd1d47d4be799736919e012d2a0e4060a4ac0ef46080f0bcb64b51c31687d6bf` |
| 257–283 | Deployment | `.agents/references/targets.md` | `8844c8002c245a99313dba0702c64d46904a36b0a96567bf450577fe77811370` |
| 284–327 | Per-module docs | `.agents/references/repository-docs.md` | `37b5fa8db94664a372930a8a97059a5fbb2ba3709d5ecbeef46489b5aea8c6b4` |
| 328–348 | Repo-level docs | `.agents/references/repository-docs.md` | `e0ad153a82f19a2797ffdadb8705d8272d8d35f7e5d2ca3fb18fc21c93ef477a` |
| 349–588 | Conventions | `.agents/references/swift-conventions.md` | `1acf240e35bc195f8a5293020aaf7e06380ca8ee63a7751db38624775c2efaac` |
| 589–597 | Generating the Xcode project | `.agents/references/build-system.md` | `9eb9a1ef002a6bc778ffa7e015353b72ff7124c48264d01a58cd612357955363` |
| 598–625 | Running tests | `.agents/skills/running-tests/references/test-contract.md` | `f2eada6519c345886b1c221197b48e542475d83540fe31746853a49c5541d24e` |
| 660–686 | Codex worktree specific instructions | `.agents/references/environments.md` | `2237929a028decdbc7f442341bfff8300e846ebd14d4210758f48f8c29398cde` |
| 687–788 | Cursor Cloud specific instructions | `.agents/references/environments.md` | `0b5012d46a21028a8710a10d5f5988fb0dc8733e67b5bea4cb4b33204bd2fb74` |

## [Where/AGENTS.md](https://github.com/kyleve/Stuff/blob/b629d56ac44a3f2a5ea59c3d6ae9cd5401f37674/Where/AGENTS.md)

| Source lines | Subject | First destination | Original SHA-256 |
| --- | --- | --- | --- |
| 85–121 | Spans | `Where/Guidance/logging.md` | `8a9d4de6ccd66af123de92117fe8b7fa4764f488ee06835d4ecd52e0301a219e` |
| 122–186 | Scopes and the launch | `Where/Guidance/launch.md` | `f1287e77fd1911408b450f788b5f8d95810ce1f3b089e197a9d85a261cd81dd4` |
| 187–210 | Navigation | `Where/Guidance/presentation.md` | `33148664429758bca66b70a4ca3a1c8b0052dfce3f9d0892513f0bad8bd5252a` |
| 211–232 | Localization | `Where/Guidance/presentation.md` | `50961e9f67836d876cefb724f59e39400bb9b235c4a980909f1dfd82043603b1` |
| 233–250 | Dates | `Where/Guidance/dates.md` | `28c74a2d3980db87b733ddeab640de20134e3839c31ed64e72c11357bf529671` |
| 251–258 | UI construction | `Where/Guidance/presentation.md` | `4846a4c6bec9d8b762c1be3397feeaead93635a316c108245f73844511ea4480` |
| 272–290 | Installing to a device | `Where/Guidance/installation.md` | `4907fbc1e988d594f75cc410d4672dd9dd7e68c0916071746d9632818db7eca7` |
| 291–309 | Testing | `Where/Guidance/testing.md` | `adab2dd983173e905a48881ba3868fe454434c937017717ab84107c2b1940e6c` |

## [Where/WhereCore/AGENTS.md](https://github.com/kyleve/Stuff/blob/b629d56ac44a3f2a5ea59c3d6ae9cd5401f37674/Where/WhereCore/AGENTS.md)

### Moved to `Where/WhereCore/Sources/Backup/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 66–70 | Export from one snapshot | `bac1a13e04e949053be34da56fd4672b708fb6473ed1d46fe97015e48b997f7d` |
| 71–74 | Preserve local consent on import | `4582905cbd372da010cd5cd74b7318cee128f64f0251d5967dc897480065d7b1` |
| 75–78 | Recover interrupted imports | `982b0cfa034f96c6bcae460d4e54b54f654f65b7dacf3d2c9c499f77901a2d72` |
| 79–82 | Decode archives strictly | `01ad9e91fd3b8aedb372ff2bf7836cd47c36e75b2485ca414e17c33966725734` |

### Moved to `Where/WhereCore/Sources/Forecasting/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 83–85 | Resolve revisions by stay identity | `98ae19005b52ca95b31a5707427840b2adc8bbfa8602093f7c1db82bcc557d50` |
| 86–88 | Keep forecast Home separate | `ca3e235047038f278a64a6a25da994511928f497451879bf0a3efd9dd1c2172a` |
| 89–91 | Check planning windows | `9c7d0ea157d79279a0425bc92404c40367be3e16a739184ac34b49943af47eb2` |
| 92–94 | Treat location checks as advisory | `b8a1570a359df31b15ad09578513be7af19962129d5221a234471adcaa887339` |

### Moved to `Where/WhereCore/Sources/Devices/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 152–160 | Own recording consent per installation | `6f772bc2b6fd8b26cb567719fe600ddc7d95609a3a292e9c648f530e0bfb68ed` |
| 161–162 | Look up removed device names | `b1c4fd14898525318f521ab188e3d98b7aa6773c07e03938ebf64fd54915b5d8` |

### Moved to `Where/WhereCore/Sources/Location/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 142–151 | Abstract GPS acquisition | `15c25215d4368a9cdc251a45417a0fb2804d755070b6e7b3466f218b5289ddc7` |
| 163–168 | Journal the complete outbox | `4b3336824fb52bb5b1acfbaf3d8052946c078e06d5124661a9e102e498b62f85` |

### Moved to `Where/WhereCore/Sources/Preferences/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 175–177 | Distinguish card history from authoritative data | `577d03a6dc06deaf399d23d7a0e3b54ae73393d99a8bc03c84e2cf79e72560a6` |
| 178 | Store and reset local zoom preferences | `6788d5eafb741a1fd99b57ab02d47e0e737526d8ecfb0527716e6d668d68e806` |
| 179–180 | Keep welcome history together | `0e7ea5f72400772412697a2bfcb6db2188bfeed63e483e8a9520cc225943999b` |
| 181–183 | Save diagnostic intent together | `0086d10bcebb85219573faa9aeadfe9e40ef1d63431b00383a2514ec0009ef8d` |
| 184–187 | Keep themes device-local | `b8d5aa6b7c23528b1596db4ae9f3bee430c9a26cf43e4714912a8c95005971b9` |

### Moved to `Where/WhereCore/Tests/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 210–242 | Testing | `99f89671190701173a9b9740e0a0af891dc3c27aac8d4f4585348a5444c00ac2` |

### Moved to `Where/WhereCore/Sources/Days/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 95 | Persist ISO day keys | `21f37f63fb6de8611304a65dc4d4fdec62ad200d3140aade52aff4b9265a9285` |
| 96–106 | Represent logical days with CalendarDay | `7231124ce9e0494f6c6f5858b11ad69aa0be7e373376c6eb0b6f33d5f4b1a90b` |

## [Where/WhereUI/AGENTS.md](https://github.com/kyleve/Stuff/blob/b629d56ac44a3f2a5ea59c3d6ae9cd5401f37674/Where/WhereUI/AGENTS.md)

### Moved to `Where/WhereUI/Sources/Settings/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 16–27 | Share one update model | `5bd18b957279921c6866169bd20096a0ff5479ebb162819efba770a93eded96d` |
| 36–38 | Inject the configured app icon | `eaaa63af57693c31b3bd8bfcef5d0e4c6e6d14c778b57c27ff3904c2d730f3ba` |
| 55–57 | Restrict backup import to onboarding | `5ffe6f3e5cc7a9ceb622b91ac321c47de24a4d5500009614f7ea997cd0da15ff` |
| 58–61 | Represent saved and effective diagnostic settings | `b35ac6bda51c93ec06268ed4b95cd76e3009711695ee1953362fbc1aee301c1b` |
| 62 | Respect each personal-data grant | `389a6ef1aeb11e5f5d9e9916b0c969567addbec8da8f1e42bafdc8a8fa2a8730` |
| 290–297 | Feature discovery | `d18f4b8d2beff5ca1a9b3683fde5a3971b99b045edd909a2025f00bd3e86bfe0` |

### Moved to `Where/WhereUI/Sources/Launch/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 39–41 | Bridge installation context to UIKit and files | `840657d8b7392c818511b05f56e67637a0057d5a745df8aa47cbb74a82d97e4c` |
| 42–47 | Persist installation identity and recording choice | `ce9ddff71b201d95d52846d6f8a81c103404aefe5bd777e9f99f4ca08abcc00e` |
| 48–50 | Retire the sidecar atomically | `499e196595653bb7af4f6fefa3bc23515b9c3c4120a0f8e8915deefea6889345` |
| 51–54 | Reconcile pending imports | `302bc6c3005d355e4be8bdb842e1953892625debee828a9069a8c974ea076fde` |
| 158–161 | Pass the splash duration through the root | `9337cb8be84bc3d9c40444586d70198c9d5e9e13b4a53958962f2184e974702e` |
| 191–195 | Declare measured launch steps | `ba22a7718875e837780cbd1069fcf0ba630d5d627d2cfa1dd2fb4fbedbd3cdeb` |

### Moved to `Where/WhereUI/Sources/Developer/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 63–67 | Limit developer accordion updates | `5e0651038c2f064fc8f2b992ff4a5d9b1c888eec1fd93049e54b5c7d2ada10ec` |
| 68–70 | Keep debug logs reachable | `29e57ca31483d53ea16359a2ba94af20e4878fa7edbc416d806227f422120bac` |
| 71–72 | Retain the card designer draft | `8815ab623c876f3eda0ac21ee9e12c46152191b1071a076f7b876788ce34e255` |
| 73–78 | Confine Flyover to debug builds | `78c2fbf16b7533bda90510bec7d1a941a69c2aad0a764f3e2ee8e70da655d52d` |
| 79–82 | Derive screen IDs | `c8ed6df974bfa917617489a5692d93465e186426cda97110f38a28fed86ee99d` |
| 83–84 | Retain the loaded catalog | `428665fd1ab0ed7c0ab5c322c0240fa00a4515dc9afdae748befeae3f05ce395` |
| 85–86 | Build a world per hosted export | `0a92dd42a68236116eb4e1fa8038ef3b82b3d070fddf659f873a035cdf13b606` |
| 87–88 | Export stable screen IDs | `31072b74ca69ba9f27abd27bfecec33d8af0de83095b1bc58073bba8624bf4e2` |
| 89–90 | Present Flyover full screen | `5481334d7239d42a0e0367002671d87e907a5cb725ada959cbed08ac30c1ea60` |
| 91–92 | Register leaf screens with default navigation | `764806ea4be92812c118e09784e99a04417eca938db56e0aee0a54f35ded2634` |

### Moved to `Where/WhereUI/Sources/Year/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 113–115 | Publish flight review state consistently | `9d6fbd587d4c0de67aed875e6e5da0d1fff42cac71eaf2ffa835e777dbb9b86a` |
| 116 | Expose one accessible month | `568bd094f222e66c4f5b82d8463320eba03a9281b253e1ad0677e63548573cd0` |
| 117 | Decide month availability centrally | `cad578562a994d29f034f576f6849feb04b1fee9ec15b67df3133adf12d77fb4` |
| 118 | Inject and persist calendar zoom | `343fe30a3a5de6f30ecfcee9653ee24e81decfa2dd82bd982622b9cbf497a1dd` |
| 119 | Animate zoom after scroll settles | `dc6a853ec6ceeabc6d277e393b073a9dc470e261ecadcf87d69d2d6186524d9d` |
| 120–124 | Keep flight events independent of dismissal | `94da12491c1903e5f3b34869975b530b474ff18f453be29c03ba3ef1203a5485` |
| 162 | Measure the whole calendar and timeline | `217884cd819fdb5c4b42e3dfda83b3a1641dea18e5b9917ac2fba861c13a93b5` |
| 163 | Use one navigation stack across sizes | `857cdbec2044bc25657dbf09595cb8bfb0920b3f5ea2701df60782fceff9b399` |

### Moved to `Where/WhereUI/Sources/Resolution/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 125–126 | Preserve raw GPS paths | `b3f85a03e7598d4b7b3024b01727097481bd830b2638a97765c80c39bee528a0` |
| 127–130 | Coordinate automatic corrections in Core | `aac090182b0e4244fa67d18d7417d26b1076a54ae2625754e2976f2189836b76` |
| 131 | Resolve historical device names | `51d2545c678e9b7ff33ca85fb284627cf4c3d51e2ee8172218bd6f4cdca328a2` |
| 132–133 | Display and restore reviewed decisions | `d20394c10a31f50a40c7b5fdb7539042e861d50fefb81855e886475e6b2c20ce` |
| 134–135 | Expose each actionable flight point as a button | `75f419b7240c1ab312f4d841bee8840ba5eb0f7b7527f2803d8a228013cd5871` |
| 136–137 | Use this installation's flight assessment | `82d6f99cddeb2692242b6891e3965dd4b882d3d8d71fc07f1ca7937310ec28cd` |

### Moved to `Where/WhereUI/Sources/Shared/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 98–112 | Share prepared region geometry | `d87e5d4d9e271aaf388a1f956dae00656424745cbb73b73cd4f55d2a975dddc2` |
| 138–140 | Load cached region artwork | `86e7ad3d2eb1b2c507791030e6b710b8f5b0b4eb86470abe46f02dda08c85b32` |
| 186–190 | Control continuous motion | `9922900795b7eeca31e1e1c5781b1b7e7e8e0f149fc5b5fcb7885c2b56413298` |
| 196–201 | Wrap the compact date picker | `0e39e7b1ec69056f397606f0cb007674907e35cb19cd15dbc2279e6284269808` |
| 231–289 | Design system — WhereStylesheet | `b72b871896d963824b3ed5b7be1bec1aa98bbb638aa35d47007757def33538d4` |

### Moved to `Where/WhereUI/Sources/Primary/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 141–143 | Coordinate Locations state and estimates | `ac9e6088a1488b1fd4d97cd8f974ad3c9948d8c7d15bbc213b6d4aad42e36cb8` |
| 144–147 | Use the full visited set for the background | `2f6204f9032ffe719b1c3c987b86c9bb2c6f5d9dda89a5c6c4e0c419896c2fa6` |
| 148–149 | Use configured primary regions | `71cc65fd33db9c5418767eff69fecf50ab986b33a5a05df4a1a5ce44cd3c6514` |
| 150–153 | Resolve Elsewhere from one snapshot | `773b22a0306e87520b74d2278ae12d399492e760b93ba0debcb94e201fbcc0f8` |
| 154–157 | Use the loaded report for card points | `135373af30b7edf9fcf82ca403594a84f51bd72ad278b048131dea55cc215f47` |
| 164 | Hide estimates only with both panes visible | `c9db9ebed3c5722d4edd20ccd5d303057616a4f1eb0852ccd5860a700d01b83e` |
| 165 | Show selection only with both panes visible | `bedd30c711a23b6d49438c14ede3cfa53ff764579bb3b4949dc777dd1c41a277` |
| 166 | Retain navigation and editors across folds | `d866c005438285020f3657ef71d34efed5e5bae8ee4311763b48d1b75add2b42` |
| 167 | Assign reserved regions and pane limits | `826d7bb46b7d21c52d87456fe90646128b2857e7aeed34128413abfe999f4f25` |
| 168 | Keep two columns when they fit | `fabf9153848ff2be9fc4f3ffc5582bca54872a44f67c4e99654fb0336977d048` |
| 169 | Restore only the relevant scroll position | `3763f3cfeffebf77bf52d525aef58072175e9aab5bc346c3fd43d49d4c75124c` |
| 170 | Use typed calendar anchors | `544fb400a44689cd319d62456109e1970329847ad6d7d367a8533c63ed7d10f1` |
| 171 | Present loading and failure once | `bd4fe5f7b6ada47947e89cdae7c964b846c28e73a94855d5f9da833db1947f5d` |
| 172 | Separate pane content from navigation | `475567e4d9b8c1d01250486bd9cb8bdcc8a452a0107c599776d3d760f91811af` |
| 173 | Limit synthetic regions to debug tests | `e0f2eea5efa09ab9269a2f5522cd1b5772c85260ba4b4e2628f17985dc14a0d3` |
| 202–205 | Reconcile cards from visible data | `7c48ece04b4aa1d876d189c7a965ef62c48cb26b3b277f97b3b66690134cf54c` |
| 206–209 | Coordinate counts and rank motion | `28c7f32d01e678d0030076de35679972a005df4fe13b3a7ef4109382d1785a89` |
| 210–211 | Preserve settled display order | `67ffb248565c69d288029bf7b737cde5cf783858734bf5093f9ffaeefb7b9229` |
| 212–215 | Keep estimates in the summary | `69c02d3f047b9cbc039190636d6609a9c239013093b2641e637b17290a7f504e` |
| 216–217 | Choose primary silhouettes | `9d428f2a547c75b7b7ab8932fe37167f47d66bc0f384f0f8f3ceae6a786e5699` |
| 218–219 | Separate ranked glass containers | `395e9c1d1d3be2256834b9aa47ce061e1d264d190e88374bd4789a96d0601da3` |
| 220–221 | Preserve card identity during crossings | `3effcf88a46b33253f20adcc2674be3268c39085be79de237e966fcb889346f3` |
| 222–224 | Animate reordering through layout | `a19a3de60ce3c3fa977608df08a313b21272532484f25ff5542a1d0ecf90056f` |
| 225–226 | Separate ranking and zoom namespaces | `19b01e2b5838ce5ec9dfe3d321eca6154c850f00016fa599aefb53310b67fb18` |
| 227–230 | Inspect two overtakes in the lab | `ffefc615bc7b2470270e2efc95d03384ca0b0557ed14951e8753baaa49d98f4e` |

### Moved to `Where/WhereUI/Sources/Forecasting/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 174–176 | Keep itinerary domain logic in Core | `e9c30e2dfae6576d21c6e29a766c5b76909ddab0a9697578d43da0d1d1a9d577` |
| 177 | Edit planned stays independently | `9b4dee28d1a1b14242af6994d15372ab6124ac644e9773db4e75762fa3e1be3a` |
| 178–179 | Gate forecast displays | `5414e875eebc2a4d60913ac7680814b71edd27fd3d0c112d571e4f41fab1c83c` |
| 180–181 | Separate projections from recorded history | `64aab8b917f70213820b7a1623b0243d87715b77c1f14c9cf4420132a2c86a04` |
| 182–185 | Select future years without changing annual estimates | `b85c336bdf7c23b395ae877cd338fe62dbd444de89c71499a33b062e871fa42c` |

### Moved to `Where/WhereUI/Tests/AGENTS.md`

| Source lines | Subject | Original SHA-256 |
| --- | --- | --- |
| 298–353 | Testing | `abce3dc8cf92b50fe7641e90c73a28876c10c2cfbb563c855bc72234dc9b1163` |

## [Shared/SnapshotKitTesting/AGENTS.md](https://github.com/kyleve/Stuff/blob/b629d56ac44a3f2a5ea59c3d6ae9cd5401f37674/Shared/SnapshotKitTesting/AGENTS.md)

| Source lines | Subject | First destination | Original SHA-256 |
| --- | --- | --- | --- |
| 139–170 | Three rejected snapshot experiments | `Shared/SnapshotKitTesting/Guidance/experiments.md` | `3edba01748b3816d6b3fa29da0838da51f66be4c565ad1098c98e91b65c37fbf` |

## [.agents/skills/github-workflow/SKILL.md](https://github.com/kyleve/Stuff/blob/b629d56ac44a3f2a5ea59c3d6ae9cd5401f37674/.agents/skills/github-workflow/SKILL.md)

| Source lines | Subject | First destination | Original SHA-256 |
| --- | --- | --- | --- |
| 58–80 | Ad hoc installable builds | `.agents/skills/github-workflow/references/installable-builds.md` | `262e5429d00e26ce5a3a81d9a7489ffaca196d2e050cbfdb74b739e8bbf84553` |
| 111–301 | Writing the PR body | `.agents/skills/github-workflow/references/pr-writing.md` | `0923abafb990b9e5b5926e9e0619a95bd5384496fadf12867498a7d4d54afd07` |
| 310–331 | Screen snapshot comments | `.agents/skills/github-workflow/references/screenshots.md` | `5bfd2c26920197e325767f59772ac57cfed9fe06d2cfd1325ac05420b5ef2b12` |
| 332–410 | Creating and maintaining stacked PRs | `.agents/skills/github-workflow/references/stacks.md` | `7ef1adba77a599855ac53dbb3ac6680d67ab5eca2e95c9dc654c36bd2c05036b` |
| 411–431 | Merging main and other branches | `.agents/skills/github-workflow/references/merging.md` | `fa332ae012bda03c63e0eac1633c0248c562a88c505bcb2651ca5e64c0eb5d4c` |
| 432–470 | Review comments | `.agents/skills/github-workflow/references/review-replies.md` | `fe49da4627fc18c01016dde3816bce6bfea7b4f958f99fcba052f4beca5f488f` |
| 478–493 | CI | `.agents/skills/github-workflow/references/ci.md` | `05d5378c6e58c4c3435ed0203a37f91e1ced352e110faff975484639aee309ad` |

## [.agents/skills/building-ui/SKILL.md](https://github.com/kyleve/Stuff/blob/b629d56ac44a3f2a5ea59c3d6ae9cd5401f37674/.agents/skills/building-ui/SKILL.md)

| Source lines | Subject | First destination | Original SHA-256 |
| --- | --- | --- | --- |
| 51–152 | Build appearance through Broadway | `.agents/skills/building-ui/references/broadway.md` | `316bc8fdb73ad5a5224ac94c42a6c17313206ae87055ec2f2973c3f096f5b290` |
| 153–166 | Blend subtle card outlines with their surroundings | `.agents/skills/building-ui/references/broadway.md` | `897c38da45e3587943b908da83a83c31ec29654c4a44cc3be3293d09a78f12b2` |
| 167–200 | Build with Liquid Glass | `.agents/skills/building-ui/references/glass.md` | `6c799ddeeca658fdc3207f2ad8a2882fd6a9ac964eebe2c557abde76f3c9e0ae` |
| 201–226 | Make layout adaptive | `.agents/skills/building-ui/references/layout.md` | `44621ae7d1b77fef9f474b7323c6003a0c7edaddf76d884c61b0a38ea79c20f1` |
| 227–244 | Build for accessibility and localization | `.agents/skills/building-ui/references/accessibility.md` | `8138417e5a30c29122d0471e694f08cfb6f1c32c1fe9648ecd1d3621b1e82119` |
| 245–255 | Keep UIKit bridges focused | `.agents/skills/building-ui/references/uikit.md` | `890e2bae56627237d22c8ade7724ff6b0869c5fe92d4f01b2c426e1947d6f723` |
| 256–316 | Author previews and image coverage with the view | `.agents/skills/building-ui/references/previews.md` | `89b8c662fbf1bd5e1be19bc46f4624bcea032037104e17683f2225dff8becdc8` |

## Main integration

While the split was under review, main added a rule about Device Layout Lab. Switching profiles must keep the mounted demo and navigation alive. Reset Demo is the action that replaces them.

Integration `cf955503a` moved the [whole rule from WhereUI, line 85](https://github.com/kyleve/Stuff/blob/2e27fc5ba8d6d9f37daf39f83848af34a8b3ef5a/Where/WhereUI/AGENTS.md#L85) to the [Developer instructions](../../Where/WhereUI/Sources/Developer/AGENTS.md) without changing its text. Its original SHA-256, excluding the trailing newline, is `d925f333010ab42ce57fc05db3a7a4c261374d2c2fa9be816b39fae6bd695c73`.
