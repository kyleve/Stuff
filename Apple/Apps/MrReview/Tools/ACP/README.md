# Codex policy for Ask now

The [Mac service](../README.md) uses a separate ACP process for each question. The trusted installation selects the adapter, Codex executable, working tree and optional source conversation. A review link cannot supply those settings. Batch review has broader authority and uses its own launcher.

## What you authorize

Use this with a trusted installation, operator account, checkout and Codex configuration. A question can include private plan text, previous discussion, Codex instructions and conversation history. The signed-in provider can receive that context and the files the agent reads. Codex can retain the fork locally. Any paired installation can ask the answering agent to investigate tracked text across the checkout. Inspect what the checkout and linked conversation contain before granting access.

An original conversation can stay open while Ask now forks its stored history. Work still underway may be missing from that history. The underlying Codex writer lock can prevent a second client from resuming the original for a batch. Leave the original alone and use the manual handoff when necessary.

## How the question stays read-only

- The service starts the adapter and Codex in a new, empty private directory outside the checkout. The wrapper rejects project configuration in its ancestors and disables automatic project documentation. The adapter can mark a working directory trusted after initial discovery. Launching in the checkout could therefore start a project-supplied server that the earlier check missed. Only the reader needs the checkout path.
- The service supplies [the policy](policy.json) to the adapter per session. [The wrapper](review-codex) also sets the corresponding startup flags. Applying them only at startup can leave tools available when the adapter loads a thread.
- The wrapper derives a temporary catalog from the installed Codex models. It keeps their names and reasoning settings while removing shell, patch, delegation and Code Mode defaults. The named read-only permission profile restricts filesystem access and disables tool network access. The explicit temporary directory denials matter on macOS, where the minimal runtime profile can otherwise allow temporary writes.
- The wrapper disables configured MCP servers by name and checks the resulting inventory. It registers a single [checkout reader](checkout.py). Its operations list tracked paths, search literal text and read numbered lines. The reader sees the current working copy, including unstaged edits to tracked files. Untracked paths are unavailable. Search can be partial. Narrow the prefix or continue at the reported offset. Each file must be regular, singly linked UTF-8 text up to 1 MiB. Opening each component relative to a pinned directory rejects link traversal.
- A branch or checkout replacement detected around a read stops the helper. External editors can still change contents during investigation. Confirm important citations against the version being reviewed.
- A fork can remember a desktop tool name even after losing access. The wrapper refuses all requests back to the client, including inherited actions, interactive input and approval. It checks the workspace, model and permission profile on the single permitted turn. It rejects extra model turns, including the adapter’s optional title generation. The Mac service separately decides whether the answer can still be appended.

These controls assume the trusted programs, local account and checkout configuration stay trustworthy throughout the request. They do not isolate malicious local operators. Codex still needs its own authentication, session storage, instructions and platform runtime. The reader’s file limits apply to its inspection tools. A source conversation can already contain information from elsewhere, including earlier instructions. A branch that changes away and back between checks can escape detection.

## Verify a change

The supported combination is `@agentclientprotocol/codex-acp` 2.13.0 with the installed `codex-cli 0.174.0-alpha.17`. Unknown builds fail closed. The app may update its CLI independently. Before admitting another version, inspect its tool defaults, update the candidate version guard locally, then rerun these checks from the trusted repository root.

```sh
python3 -I Apple/Apps/MrReview/Tools/ACP/test.py
python3 -I Apple/Apps/MrReview/Tools/ACP/inventory.py "$(command -v codex)" /absolute/path/to/codex-acp
```

The ordinary host suite includes the first command. The second needs the actual programs. It uses an isolated home and a synthetic model on loopback. It keeps an ordinary source writer open, forks through the real adapter, checks the declarations and withdrawals sent to the model, and attempts a synthetic inherited action. It must receive an explicit refusal. It also injects a project server and untracked instructions into the original checkout. Neither may appear in the fork. MCP resource discovery may still appear. Only the tracked text reader is configured and it supplies no resources.

Also exercise a signed-in synthetic fork. Put a random fact in the source conversation and a different fact in a tracked file. Verify both in the answer, then test transfer and revocation through the service. Keep questions off if a candidate build exposes broader authority or cannot establish the required profile.
