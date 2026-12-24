# Markdown summary of how the direct inputs differ between two flake.lock files.
#
#   jq -rn --slurpfile old old/flake.lock --slurpfile new flake.lock -f scripts/flake-lock-diff.jq
#
# Prints a count, then a table (input, old and new revision with commit date,
# link to the upstream diff) inside a <details> element. Inputs that follow
# another input have no lock node of their own and are left out.

def direct($lock):
  $lock.nodes[$lock.root].inputs
  | with_entries(select(.value | type == "string") | .value = $lock.nodes[.value].locked);

def date: if .lastModified then (.lastModified | todate | .[0:10]) else "" end;

def version:
  if . == null then "–"
  elif .rev then "`\(.rev[0:7])` \(date)"
  else (.narHash // "" | .[7:15]) as $hash | "`\($hash)` \(date)"
  end;

# Link to the upstream diff for `github`, `gitlab` and `https` `git` inputs. Other inputs
# (tarballs, paths) get no link.
#
# The lock doesn't say which forge serves a `git` URL (Nix has no Forgejo fetcher), so
# every one is assumed to be Forgejo or Gitea (Codeberg, git.karatabi.org), which serve
# `<repo>/compare/<old>...<new>`. A `git` input on another forge (cgit, sourcehut, a
# self-hosted GitLab) would get a broken link: give its host a branch of its own.
def compare($old; $new):
  if $old == null or $new == null or ($old.rev // null) == null or ($new.rev // null) == null then ""
  elif $new.type == "github" then "[diff](https://github.com/\($new.owner)/\($new.repo)/compare/\($old.rev)...\($new.rev))"
  elif $new.type == "gitlab" then "[diff](https://gitlab.com/\($new.owner)/\($new.repo)/-/compare/\($old.rev)...\($new.rev))"
  elif $new.type == "git" and ($new.url | startswith("https://")) then
    "[diff](\($new.url | sub("\\.git$"; ""))/compare/\($old.rev)...\($new.rev))"
  else ""
  end;

direct($old[0]) as $o
| direct($new[0]) as $n
| [($o + $n) | keys[]
    | select($o[.] != $n[.])
    | {name: ., old: $o[.], new: $n[.]}] as $changes
| if $changes == [] then "No direct input changed."
  else
    "\($changes | length) of \($n | length) direct inputs changed.\n\n"
    + "<details>\n<summary>Changed inputs</summary>\n\n"
    + "| Input | From | To | |\n|:--|:--|:--|:--|\n"
    + ($changes | map("| \(.name) | \(.old | version) | \(.new | version) | \(compare(.old; .new)) |") | join("\n"))
    + "\n\n</details>\n"
  end
