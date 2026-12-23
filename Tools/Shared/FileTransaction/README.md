# File transactions

Queue `replace(target:, staged:)` and `remove(target:)` on a [FileTransaction](Sources/file_transaction.rb), then call `commit`. Stage each replacement on the target filesystem before committing.

`RollbackError` identifies retained recovery material after a failed replacement. `CleanupError` reports a committed change with leftover backups. Several renames do not give concurrent readers an atomic view of all files.
