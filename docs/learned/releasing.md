# Pushing, merging and releasing

The whole way: [`../releasing.md`](../releasing.md).

- **A green compile is taken for tested.** A `[mac]` push only compiles, and a branch has no `gate`. Only a train or `main` runs everything.
- **A newer push to a branch cancels the run before it.** Don't push again while you're waiting for that run's answer. A cancelled gate counts as not passed.
- **`git switch -C <name>` or `checkout -B` moves a branch somebody else has checked out.** Look first with `git branch --list` and `git ls-remote`.
- **A `[mac]` run compiles the app and doesn't build a package's tests.** When a type loses a method, build that package's tests before you push.
- **The same commit is tested twice over.** Once your work is done, push it with `[full] [mac]` to `claude/train-<name>` only, not to your own branch as well.
- **`merge.sh` says the lock differs from the proven tree.** See [lock.md](lock.md): the lives have to pass on those sources first.
- **Words get out of date about which build someone has.** Name the version and the date: "works on an iPhone" needs both.
- **`swift format lint` passes with warnings that stop the Mac's build job.** Run it as that job does, with `--strict`, on each package you changed (`.github/workflows/ios.yml`, step `swift-format`).
- **Two branches join without a conflict and don't compile.** Each was right alone. Build and test the joined commit before anyone is told it's done.
- **The same thing is built twice, by two people.** It stood on two lists. One list for each piece, with one name on it.
