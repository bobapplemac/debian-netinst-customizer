#!/bin/sh

# This hook is installed only by the custom preseed. Keep the version-specific
# entry point small and let Debian handle disk discovery, recipes and commits.
if [ "${1:-}" = setup ]; then
    set -e
    install -m 0755 "$0" /lib/partman/display.d/10initial_auto

    # Keep existing arrays and volume groups inactive. In particular, MD
    # assembly can update member disks before anyone has selected a target.
    for hook in /lib/partman/init.d/25md-devices /lib/partman/init.d/26lvm-devices; do
        if [ -f "$hook" ]; then
            chmod -x "$hook"
        fi
    done
    exit 0
fi

. /lib/partman/lib/base.sh
. /lib/partman/lib/auto-shared.sh
. /lib/partman/lib/recipes.sh

# partman re-enters display.d after a declined confirmation or failed check.
# Discard its working state before returning to the installer menu. Partman
# stops parted_server on exit 255, dropping any uncommitted table changes.
pending=/var/lib/partman/custom-guided-pending
discard_plan() {
    cd /
    rm -rf "$DEVICES"
    rm -f "$pending"
    exit 255
}

[ ! -e "$pending" ] || discard_plan

# Always require a fresh answer, including after backing out and retrying.
db_fset partman-auto/select_disk seen false
disk=$(select_auto_disk) || exit 255

# Check the same size limit as choose_recipe, which would otherwise fall
# back to the stock recipes if the configured expert recipe does not fit.
cd "$disk" || exit 255
db_get partman-auto/expert_recipe || exit 255
[ -n "$RET" ] || exit 255
recipe_file=/tmp/custom-guided-recipe
printf '%s\n' "$RET" > "$recipe_file" || exit 255
decode_recipe "$recipe_file" default
if [ "$(min_size)" -gt "$(convert_to_megabytes "$(cat size)")" ]; then
    db_input critical partman-auto/no_recipe || true
    db_go || true
    exit 255
fi

touch "$pending" || exit 255
# Keep only the chosen disk in partman's working set. The recipe's update
# hooks and the commit scripts otherwise visit every device in this list.
# This removes installer state directories, never the block devices.
for device in "$DEVICES"/*; do
    [ -d "$device" ] && [ "$device" != "$disk" ] || continue
    rm -rf "$device" || discard_plan
done

autopartition "$disk" || discard_plan

# The selected disk now has the ESP and root methods. Use the native Finish
# status so partman runs its checks and asks before committing.
exit 100
