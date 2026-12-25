#!/bin/sh
# Prints which of the packages in $PACKAGES one `rules` job tests. The jobs run side by side, so a
# push waits only for the slowest. A package named in no group, a new one too, goes to `rest`.
#
#   PACKAGES="…" rules-group.sh <group>    a group from the list below, or rest
set -eu

pages="Windows Look PhoneTest"
plans="Messages PlanEngine"
saved="Promises SavedFiles TryPages"

case $1 in
  # The kit's own tests, and its lives on the real lock: two halves of Proof, told apart by
  # PROOF_PART in test-rules.sh.
  kit | lives) group=Proof ;;
  pages) group=$pages ;;
  plans) group=$plans ;;
  saved) group=$saved ;;
  rest) group= ;;
  *) echo "no group is called $1" >&2; exit 1 ;;
esac

picked=""
for name in ${PACKAGES:-}; do
  if [ "$1" = rest ]; then
    case " Proof $pages $plans $saved " in *" $name "*) continue ;; esac
  else
    case " $group " in *" $name "*) ;; *) continue ;; esac
  fi
  picked="$picked $name"
done
echo $picked
