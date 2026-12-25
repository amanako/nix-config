# CI

For maintainers: what runs where, and what has to be set up outside this repository
for it to work. The workflow files show the steps themselves.

<!-- toc -->

- [Where things run](#where-things-run)
- [Setting it up](#setting-it-up)
  * [Mirror to GitHub](#mirror-to-github)
  * [Woodpecker](#woodpecker)
  * [GitHub Actions](#github-actions)
- [Lock file updates](#lock-file-updates)
- [Releases](#releases)
- [Building SD card images](#building-sd-card-images)
- [When something fails](#when-something-fails)

<!-- tocstop -->

## Where things run

The repository lives on Codeberg, which pushes every change on to a mirror on GitHub.

| | Woodpecker (Codeberg) | GitHub Actions |
|---|---|---|
| Files | [`.woodpecker/`](../.woodpecker) | [`.github/workflows/`](../.github/workflows) |
| Does | Checks, lock file updates, releases | Builds every host and fills the [binary cache](../README.md#binary-cache) |
| Runs for pull requests | yes | no |

GitHub is there for its x86 and ARM runners: the checks evaluate the hosts but don't build
them, so a package that fails to build passes them and only shows up in GitHub's build.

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
| `GITEA_TOKEN` | Codeberg access token that can write the repository, and its issues and pull requests. Pushes the update branches, opens pull requests, creates releases and prunes branches. |
| `GITHUB_TOKEN` | GitHub token without any permissions. Only raises the rate limit while updating flake inputs. |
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

Add `CACHIX_AUTH_TOKEN`, a write token for the Cachix cache, to the repository's Actions
secrets.

## Lock file updates

Every two weeks Woodpecker updates `flake.lock` on a new `flake-lock-update/<date>` branch and
opens a pull request into `dev`. The mirror carries the branch to GitHub, which builds
all hosts from it. So before integrating an update:

1. Check that the pull request's checks pass and look out for warnings as well.
2. If something is wrong, push commits on top of the branch and squash them afterwards.
3. Check that the build of the same branch passes on GitHub. Its result doesn't appear in the
   pull request. Afterwards the new packages are in the cache.
4. Fast-forward `dev` to the branch, or rebase the branch first if `dev` has moved.

Branches older than 30 days are deleted each month.

## Releases

Every push to `main` that passes the checks is tagged with its date (`2026.01.31`, then
`2026.01.31.1` for a second one that day), with the commits since the previous tag as notes. Nothing
has to be tagged by hand.

## Building SD card images

Run `build-images-manual` from the GitHub repository's Actions tab. It takes the names of
aarch64 hosts, or builds all of them when left empty, and puts the images in the Cachix
cache, from where `just image <host>` downloads them as long as the commit is the same.

## When something fails

| Fails | Reproduce with |
|---|---|
| `check` | `just fcheck` |
| `lint` | `pre-commit run --all-files` in the dev shell |
| GitHub build | `nix --accept-flake-config build .#hosts` (hosts of this machine's architecture) |

- **`bump-flake` fails to push or open the pull request, or `release` fails:** usually an expired
  `GITEA_TOKEN`.
- **`lint` passes locally but not in CI:** the hooks only ran on changed files. Use `--all-files`.
