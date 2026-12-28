# Ask the planning agent through ACP

If you ask why the plan uses LifecycleKit, Codex can recall the design discussion and look up how Where starts. A separate conversation handles that question while the original keeps working. Mr Review saves the answer next to your selection. The rest of your batch stays queued.

The Mac speaks the [Agent Client Protocol](https://agentclientprotocol.com/protocol/v1/session-setup) to the [Codex adapter](https://github.com/agentclientprotocol/codex-acp) over local pipes. This release supports Codex. The Mac owns the association and the final write. No agent credentials or conversation IDs belong in a plan, pairing link or commit.

## Set up a trusted checkout

Enable this only for an account, installation, checkout and conversation you trust. Keep ordinary reading and discussion available for other checkouts with plain `./mr-review serve`. Anyone with a paired device can ask about material elsewhere in this checkout and in the linked conversation. Review who has access before enabling it. A configured Codex provider can receive that context. Codex can retain conversation history, including forks. Inspect replies before publishing them.

Use an app and service that both speak API `mr-review-0013`. The read-only integration currently checks for `codex-cli 0.174.0-alpha.17` and adapter 2.13.0. Tool availability can change between releases. Recheck the effective tools before accepting another version. Install the adapter outside the checkout and sign in to Codex on this Mac. Use the same Codex home as the source conversation. Keep your ordinary credentials out of command arguments. Set `conversation_id` to the originating Codex conversation UUID. From the trusted installation, run the following commands. Leave the serving terminal open and use another for further commands.

```sh
tools="$HOME/.local/share/mr-review/acp"
npm install --prefix "$tools" --ignore-scripts --save-exact @agentclientprotocol/codex-acp@2.13.0
adapter="$tools/node_modules/.bin/codex-acp"
series=Plans/2026-12-06-plan-review
./mr-review agent bind "$series" --thread "$conversation_id"
./mr-review serve --acp "$adapter"
```

Alternatively, ask the agent **in that conversation** to run `./mr-review agent bind Plans/SERIES --current`. This uses its own `CODEX_THREAD_ID` and refuses to guess from titles or recent activity. For a plan without a previous conversation, explicitly select `--fresh` instead. This starts a new Codex session for each question. A failed fork never silently changes destinations.

The association is private to this checkout, branch and plan. Inspect it locally with `agent show Plans/SERIES`. Remove it with `agent unbind Plans/SERIES`. Rebinding requires fresh consent, even if you choose the same chat again. Resetting the registration removes the association. If the installation and checkout differ, supply `--checkout /absolute/path` before each subcommand. Run the adapter and wrapper from trusted locations.

## Ask about a passage

Pair your device with the mini. Check the question and the destination in **Ask now**. For a linked plan, the adapter forks the saved conversation. The fork can see the history available when it opens. Later messages in the original may be missing. The question identifies the version you selected. Files in the working copy may already differ.

The question can list, search and read tracked text files, including changes saved on disk. Add new files to Git before relying on them as supporting sources. The selected passage and recent messages travel with the question even if they have yet to be staged. The Mac opens the question in an empty directory so Codex does not automatically load tools or instructions from the project. The [read-only tools and their tests](ACP/README.md) explain what the agent can inspect. Earlier conversation history can still include project instructions. Keep the trusted installation and Codex configuration stable while work is pending. The Mac refuses requests for client tools or extra permissions. It checks the exact conversation assignment before sending and again before appending an attributed answer. Only the final response belongs in Git. Moving the question, revoking access or changing the connection can prevent a reply. Those actions cannot recall context already sent. If setup or the answer fails, inspect the connection, retry explicitly or move the question to a batch.

## Send one approved batch

Inspect the preview in the app. Copying a reference starts no work. Paste it into the original conversation (or an authorized planning chat if using fresh sessions). Alternatively, dispatch from the Mac when the original is available. In another terminal, set `series` and `adapter` as above and set `request` to the batch UUID in the copied text. Check the destination and preview before running the last command.

```sh
./mr-review batch show "$series" --request "$request"
./mr-review agent show "$series"
./mr-review agent batch "$series" --request "$request" --acp "$adapter"
```

This command authorizes a turn with workspace editing in the linked conversation. Codex can keep this permission mode for later turns. Check it when returning to the desktop. Mr Review disables automatic goal continuation for the batch process. It uses ordinary Codex configuration and asks the planning agent to follow the approved scope. The agent receives the same request as a manual paste, including permission to commit and push the reviewed series. Use it only when you trust the agent to act on that request. The Mac declines interactive permission requests. Inspect any unfinished steps, including publication, in the original conversation. A returned answer alone cannot prove a push.

If the command says another client owns the conversation, no batch prompt was sent. In that case, paste the request there or close that session and retry. Mr Review never interrupts an existing turn to insert a batch. If delivery may already have started, inspect the chat, files, replies and remote head first. A private marker alongside the preview prevents the Mac command from sending it twice, including after a reset. A manual paste bypasses this protection. Reconcile the results and confirm a new preview for remaining work. The [batch commands](../Portable/README.md#request-and-verify-a-batch) and [decision checks](Clearance.md) work independently of ACP.
