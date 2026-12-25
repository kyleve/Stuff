# Mr Review Server

Read the [operator guide](README.md) and [repository contract](../../../../../AGENTS.md).

Keep the manager and login helper separate. The UI may only use the bundled helper’s socket-only `admin` commands. A stopped service must remain stopped when checking status. Keep setup data in the locally signed bundle and secrets out of activity, launch arguments, logs and screenshots. The installed shell shortcut retains the normal CLI’s offline maintenance behavior.

Run `mise exec -- ruby Apple/Apps/MrReview/Tools/host_tests.rb` for recovery, transport and release behavior. On a development Mac, `./mr-review server-app --trial` signs and registers a temporary test job. Reserve `--install` for an authorized switch on the serving Mac.
