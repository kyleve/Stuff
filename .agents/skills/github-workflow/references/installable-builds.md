# GitHub workflow: installable builds

## Ad hoc installable builds

When the user requests a downloadable iOS PR build, use the exact `installable:<id>` label for the requested app.
For example, for a Where build use the following command.

```bash
gh pr edit <number> --add-label installable:where
```

Check the [registered IDs](../../../../.github/installer-apps.json) on trusted `main`.
Multiple scoped labels combine. Reserve `installable` for an explicit request for every enabled app present on that PR.
If a scoped label is missing, never substitute the broad label. Preserve existing requests.
Each label authorizes signing PR code, including later pushes. Only add one when asked for a build.
Only same-repository PRs qualify. Conflicts fail the installable build before signing.
Removing the last request for an app retires its channel after Pages deploys. Closing the PR retires every channel.
Historical release assets remain available.

Read [the installer guide](../../../../Tools/InstallerKit/README.md) for app registration and shared hosting.
Read the app's distribution guide for its enable variable and signing setup.
The trusted controller and app registration must already exist on `main`.
After labeling, inspect the app's distribution run and follow its summary link.
Verify the built SHA in the plan or summary. The PR controller itself runs from `main`.
Report the install page as ready only after **App Install Site** succeeds.
The shared homepage lists main builds. PR builds live under `/apps/<app-id>/`.
