#!/bin/sh
# Says on a commit how its compile went, the same from GitHub's Macs and from any other: a status named
# `compile`, and for a failure the end of the log on the branch renders/compile/<branch>. The repo is
# public, so nobody's folders go in.
#
#   report-compile.sh success|failure <log>    from the checkout that was compiled
set -eu
state=$1 log=$2
repo=${REPO:-adit-rah/toll}
branch=${BRANCH:-$(git branch --show-current)}
sha=$(git rev-parse HEAD)

tidy() { sed -e "s|$PWD/||g" -e "s|$HOME|~|g" -e 's|/Users/[^/ ]*|~|g'; }

said="compiled"
url=${RUN_URL:-}
if [ "$state" != success ]; then
  said=$( { grep -m1 -E 'error: |::error::' "$log" || grep . "$log" | tail -1; } | tidy | sed 's/^::error:://' | cut -c1-140)
  said=${said:-did not compile}
  if [ -n "$branch" ]; then
    text=$( { grep -E 'error: |::error::' "$log" | sort -u | head -40; echo "== the end of the log"; tail -60 "$log"; } | tidy)
    blob=$(printf '%s\n' "$text" | git hash-object -w --stdin)
    tree=$(printf '100644 blob %s\tlog.txt\n' "$blob" | git mktree)
    commit=$(GIT_AUTHOR_NAME=compile GIT_AUTHOR_EMAIL=compile@localhost GIT_COMMITTER_NAME=compile \
      GIT_COMMITTER_EMAIL=compile@localhost git commit-tree "$tree" -m "Compile of $(echo "$sha" | cut -c1-8)")
    if git push -qf origin "$commit:refs/heads/renders/compile/$branch"; then
      url=${url:-https://github.com/$repo/blob/renders/compile/$branch/log.txt}
    fi
  fi
fi

set -- -f "state=$state" -f context=compile -f "description=$said"
[ -z "$url" ] || set -- "$@" -f "target_url=$url"
gh api "repos/$repo/statuses/$sha" "$@" --silent
echo "compile: $state, $said"
