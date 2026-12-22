# MrReviewDocuments

Read the [reader contract](README.md), [product boundaries](../AGENTS.md) and [repository contract](../../../../AGENTS.md).

- Keep the checkout input policy in the shared map. Every consumer must agree on the same paths and bytes. Treat diagnostics as private until the caller checks access.
- Preserve descriptor-relative containment through every filesystem hop. A checked path string can become a symlink before an open. Never resolve an input with an unrestricted read after validation.
- Keep the package buildable with SwiftPM on Linux. Use the Git fixture tests in `Tests/MrReviewDocumentsTests` to exercise working bytes, registration changes and helpers.
- Keep installed-request replay ahead of any live draft or tip checks. The retry can arrive after both move. Preserve the single exclusive rename and use the same archive validation for staging, reads and publication.
