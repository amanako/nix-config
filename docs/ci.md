# CI

For maintainers: what runs where, and what has to be set up outside this repository
for it to work. The workflow files show the steps themselves.

<!-- toc -->

- [Where things run](#where-things-run)
- [Setting it up](#setting-it-up)
  * [Mirror to GitHub](#mirror-to-github)
  * [Woodpecker](#woodpecker)
  * [GitHub Actions](#github-actions)
- [Testing a pull request](#testing-a-pull-request)
- [Lock file updates](#lock-file-updates)
- [Releases](#releases)
- [When something fails](#when-something-fails)

<!-- tocstop -->

## Where things run

The repository lives on Codeberg, which pushes every change on to a mirror on GitHub.

| | Woodpecker (Codeberg) | GitHub Actions |
|---|---|---|
| Files | [`.woodpecker/`](../.woodpecker) | [`.github/workflows/`](../.github/workflows) |
| Does | Checks, starting the builds, lock file updates, releases | Builds every host, fills the [binary cache](../README.md#binary-cache), evaluates every aspect alone and the probes |
| Runs for pull requests | yes | no |

GitHub is there for its x86 and ARM runners: the checks evaluate the hosts but don't build
them, so a package that fails to build passes them and only shows up in GitHub's build.

It also evaluates every aspect as the only one of a host or user, which finds those needing another
aspect without including it, and the probes in [`modules/checks/probes.nix`](../modules/checks/probes.nix): aspects tried
together, or without one they integrate with. That takes over an hour of CPU time, too much for Codeberg's shared
runners. A newer push to the same branch cancels it.

On a push to `dev`, `main` or a lock update branch, everything runs in order:

1. Woodpecker runs `check` and `lint`.
2. If both pass, its `build` workflow syncs the mirror, unless it has the commit already, and starts the workflow on GitHub.
   It is skipped if nothing changed that affects the hosts, and starts nothing if the commit is already built, as when
   `main` is fast-forwarded to `dev`.
3. GitHub reports the results back. They appear on Codeberg as the statuses `github/build-hosts` and
   `github/check-aspects` of the commit, next to the checks, and link to the run.
   The commit on GitHub also gets a status for every job, as its tick leaves out runs that were started by request.
   They are pending from the start and get their results once all jobs have finished.

Pull requests from other branches only get the checks: starting a build takes a secret. Run the rest
yourself before merging one: see [Testing a pull request](#testing-a-pull-request).

Never merge or push on GitHub. The next sync overwrites it.

## Setting it up

### Mirror to GitHub

In the Codeberg repository's settings, add a push mirror to the GitHub repository and let
it sync when commits are pushed. The GitHub token it uses needs write access to the
contents and to **workflows**: without the latter GitHub rejects any push that changes
`.github/workflows`. When the token expires, the mirror stops without anything here
failing, so look at the mirror's last sync if the cache falls behind.

### Woodpecker

Enable the repository on [ci.codeberg.org](https://ci.codeberg.org), then add these secrets
in its settings:

| Secret | What it is |
|---|---|
| `GITEA_TOKEN` | Codeberg access token that can write the repository, and its issues and pull requests. Its account must be an admin of the repository. Pushes the update branches, opens pull requests, creates releases, prunes branches and syncs the mirror. |
| `GITHUB_TOKEN` | GitHub token without any permissions. Only raises the rate limit while updating flake inputs. |
| `GITHUB_ACTIONS_TOKEN` | Fine-grained GitHub token for the mirror only, with read and write access to **Actions** and nothing else. Starts the build. |
| `GIT_AUTHOR_NAME`, `GIT_AUTHOR_EMAIL` | Author of the update commits. |
| `GIT_SSH_PRIVATE_KEY`, `GIT_SSH_PUBLIC_KEY` | Key signing the update commits. Create one just for this, without a passphrase, and add the public half to the Codeberg account so that the commits show as verified. |

None of the workflows running for pull requests use a secret. Keep it that way, and don't
make these secrets available to pull requests: anyone can open one.

Cron jobs exist only in Woodpecker's settings. A workflow finds its job by name, so the names must
match exactly:

| Name | Schedule | Branch |
|---|---|---|
| `bump flake` | `@every 336h` | `dev` |
| `prune flake branches` | `40 3 1 * ?` | default |

Starting a pipeline by hand on `dev` runs both of them.

### GitHub Actions

In the GitHub repository's settings, under *Secrets and variables → Actions*, add:

| Kind | Name | What it is |
|---|---|---|
| Secret | `CACHIX_AUTH_TOKEN` | Write token for the Cachix cache. |
| Secret | `FORGE_TOKEN` | Codeberg access token that can write the repository, which setting a commit status requires. Use a separate one from `GITEA_TOKEN`, so that either can be revoked alone. |
| Variable | `FORGE_REPO_API` | `https://codeberg.org/api/v1/repos/<owner>/<repo>` |

`FORGE_TOKEN` can also push to the repository, so only the `report*` jobs get it, which run no third-party
actions. Keep it that way.

GitHub only starts workflows by request if they also exist on its default branch.

## Testing a pull request

`check` and `lint` have run on it already, but nothing from GitHub has. Read the changes first, above all to `flake.nix`,
`scripts/` and the `justfile`: the commands below run them on your machine and accept the Nix settings in `flake.nix`.

Then get the pull request into a folder of its own, which leaves your working copy alone (also with jj):

```bash
git fetch origin pull/<number>/head
git worktree add --detach ../pr-<number> FETCH_HEAD
cd ../pr-<number>
```

Run what GitHub would:

```bash
just check-aspects                             # every aspect alone and the probes, about 20 minutes
nix --accept-flake-config build .#hosts        # builds the hosts of this machine's architecture
```

For a small change, `just check-aspects <path>` (the aspects it touches) and `just check-aspects probes` (a few
minutes) are usually enough. If the branch is far behind `dev`, run `git merge origin/dev` in the folder first, to test what
merging would give you.

Afterwards remove the folder with `git worktree remove ../pr-<number>`. Once it is merged, the push to `dev` runs everything again.

## Lock file updates

Every two weeks Woodpecker updates `flake.lock` on a new `flake-lock-update/<date>` branch and
opens a pull request into `dev`. Before integrating it:

1. Wait until the checks and `github/build-hosts` have passed on the pull request, and look out for warnings in
   the checks as well. Afterwards the new packages are in the cache.
2. If something is wrong, push commits on top of the branch and squash them afterwards. Each push is checked and
   built again.
3. Fast-forward `dev` to the branch, or rebase the branch first if `dev` has moved.

Branches older than 30 days are deleted each month.

## Releases

Every push to `main` that passes the checks is tagged with its date (`2026.01.31`, then
`2026.01.31.1` for a second one that day), with the commits since the previous tag as notes. Nothing
has to be tagged by hand.

## When something fails

| Fails | Reproduce with |
|---|---|
| `check` | `just fcheck` |
| `lint` | `pre-commit run --all-files` in the dev shell |
| `github/check-aspects` | `just check-aspects`, or `just check-aspects <path>` for the aspects it names (`probes.<name>` for a probe) |
| `github/build-hosts` | `nix --accept-flake-config build .#hosts` (hosts of this machine's architecture) |

- **`bump-flake` fails to push or open the pull request, or `release` fails:** usually an expired
  `GITEA_TOKEN`.
- **`build` fails:** the mirror couldn't sync, or `GITHUB_ACTIONS_TOKEN` has expired. Its log shows the error
  message. For the sync, 403 means `GITEA_TOKEN` may not do it, and 500 usually that GitHub refused the push: the
  mirror's settings on Codeberg show why.
- **`github/build-hosts` or `github/check-aspects` stays pending:** look at the run it links to. If that has finished, its `report*` job
  failed, usually because of an expired `FORGE_TOKEN`.
- **`lint` passes locally but not in CI:** the hooks only ran on changed files. Use `--all-files`.
