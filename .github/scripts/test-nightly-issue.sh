#!/bin/sh
# Tests nightly-issue.sh against a made-up GitHub that holds at most one issue.
set -eu
script=$(cd "$(dirname "$0")" && pwd)/nightly-issue.sh
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
mkdir "$dir/bin"
cat >"$dir/bin/gh" <<'G'
#!/bin/sh
case "$*" in
  *"issues?state=open"*) [ ! -e "$ISSUE" ] || echo 7 ;;
  *"issues/7/comments"*) echo comment >>"$SAID" ;;
  *"-X PATCH"*"issues/7"*) rm "$ISSUE"; echo closed >>"$SAID" ;;
  *"/issues -f title="*) : >"$ISSUE"; echo opened >>"$SAID" ;;
  *) echo "unexpected: $*" >&2; exit 1 ;;
esac
G
chmod +x "$dir/bin/gh"
export PATH="$dir/bin:$PATH" ISSUE="$dir/issue" SAID="$dir/said" RUN=url FAILED=people
is() { : >"$SAID"; "$script" "$1"; got=$(tr '\n' ' ' <"$SAID"); [ "$got" = "$2" ] || { echo "FAIL $3: '$got'" >&2; exit 1; }; echo "ok: $3"; }
is success "" "green with nothing open says nothing"
is failure "opened " "red opens the issue"
is failure "comment " "red again adds to it"
is success "comment closed " "green closes it"
