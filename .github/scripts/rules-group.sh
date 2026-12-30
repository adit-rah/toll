#!/bin/sh
# Prints which of the packages in $PACKAGES one `rules` job tests. The jobs run side by side, so a
# push waits only for the slowest, and GitHub runs only so many jobs at once, so there are few and a
# group with nothing to test gets none. A package named in no group, a new one too, goes to `rest`.
#
#   PACKAGES="…" rules-group.sh <group>    a group from the list below, or rest
#   PACKAGES="…" rules-group.sh needed     the groups that need a job, as JSON
set -eu

# Shared out by how long their tests take with a saved build, so the jobs end about together.
lock="Lock"
drawn="Windows Proof Look PhoneTest"
screens="Screens"
pages="Stage Promises Messages PostOffice"
start="Start"
named="$lock $drawn $screens $pages $start"

# `rest` always has a job on a train: the checks on pictures run there.
# With LIGHT set, a plain branch push: the long jobs, `screens`, `pages`, `start` and `rest`, wait for a train.
if [ "$1" = needed ]; then
  needed=${LIGHT:+}
  [ -n "${LIGHT:-}" ] || needed=',"rest"'
  for group in lock drawn ${LIGHT:+-} screens pages start; do
    [ "$group" != - ] || break
    [ -z "$("$0" "$group")" ] || needed="$needed,\"$group\""
  done
  echo "[${needed#,}]"
  exit
fi

case $1 in
  lock) group=$lock ;;
  drawn) group=$drawn ;;
  screens) group=$screens ;;
  pages) group=$pages ;;
  start) group=$start ;;
  rest) group= ;;
  *) echo "no group is called $1" >&2; exit 1 ;;
esac

picked=""
for name in ${PACKAGES:-}; do
  if [ "$1" = rest ]; then
    case " $named " in *" $name "*) continue ;; esac
  else
    case " $group " in *" $name "*) ;; *) continue ;; esac
  fi
  picked="$picked $name"
done
echo $picked
