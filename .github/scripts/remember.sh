#!/bin/sh
# Tests that passed aren't run again on a branch while nothing they rest on has changed, for a day.
# "Rests on" is what packages-to-test.sh says about the commits since: the package, all it loads, the
# files its tests read, any test script or workflow. The compiler is in the name of the saved list.
# A package that failed or never ran is never in the list. Trains and main don't ask.
#
#   remember.sh filter <folder> [Package …]    prints those to run, and says which were remembered
#   remember.sh record <folder> <file>         adds the packages named in <file> as passed at HEAD
set -eu
here=$(cd "$(dirname "$0")" && pwd)
now=${NOW:-$(date +%s)}
day=86400
what=$1 folder=$2
shift 2
list=$folder/list

case $what in
  filter)
    run=""
    for name in "$@"; do
      line=""
      [ ! -f "$list" ] || line=$(awk -v name="$name" '$1 == name' "$list" | tail -1)
      read -r _ commit when <<EOF
$line
EOF
      if [ -n "$line" ] && [ $((now - when)) -lt $day ] && git cat-file -e "$commit^{commit}" 2>/dev/null &&
        changed=$(BASE=$commit "$here/packages-to-test.sh") && ! echo " $changed " | grep -q " $name "; then
        echo "remembered, not run: $name passed on the same files at $(echo "$commit" | cut -c1-8), $(((now - when) / 60)) min ago" >&2
      else
        run="$run $name"
      fi
    done
    echo $run ;;
  record)
    [ -s "$1" ] || { echo "noted=false"; exit 0; }
    mkdir -p "$folder"
    head=$(git -c safe.directory="$PWD" rev-parse HEAD)
    {
      [ ! -f "$list" ] || awk -v now="$now" -v day=$day 'now - $3 < day' "$list"
      sed "s/\$/ $head $now/" "$1"
    } | awk '{ newest[$1] = $0 } END { for (name in newest) print newest[name] }' | sort >"$list.new"
    mv "$list.new" "$list"
    echo "noted=true" ;;
  *) echo "remember.sh filter|record" >&2; exit 2 ;;
esac
