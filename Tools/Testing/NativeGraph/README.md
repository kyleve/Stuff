# Native inputs

[NativeGraph.read](Sources/native_graph.py) accepts SwiftPM package data and literal project text. It resolves source ownership, package products and target dependencies for selection, archives and architecture checks. `family_bundles` can read a focused test inventory without evaluating SwiftPM.

`script_inputs` keeps the paths each target lists in its build steps. A file included by a source glob alone cannot establish that the target runs its generator.

Use `read_package` only on a trusted checkout. Unsupported manifest expressions raise a validation error. Callers decide whether they can recover by running additional checks.
