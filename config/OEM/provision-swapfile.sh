#!/bin/sh

. /usr/share/debconf/confmodule

swapfile=/target/swapfile
fstab=/target/etc/fstab
requested_size=/var/lib/netinst-customizer-swapfile-size
enable_question=netinst-customizer/swapfile
size_question=netinst-customizer/swapfile_size
invalid_size=netinst-customizer/swapfile_invalid_size
failed=netinst-customizer/swapfile_failed

available_swap_mib() {
    grep -qE '^[^ ]+ /target ' /proc/mounts && [ -f "$fstab" ] || return 1
    LC_ALL=C df -Pk /target | awk 'NR == 2 { print int($4 / 1024) - 1024 }'
}

show_failure() {
    db_input critical "$failed" || true
    db_go || true
}

create_swapfile() (
    # Stage both files before publishing the swap file and its fstab entry.
    [ ! -e "$swapfile" ] && [ ! -L "$swapfile" ] || exit 1
    if grep -Eq '^[[:space:]]*/swapfile[[:space:]]' "$fstab"; then
        exit 1
    fi
    swap_temp=
    fstab_temp=
    trap 'rm -f "$swap_temp" "$fstab_temp"' EXIT
    swap_temp=$(mktemp /target/.swapfile.XXXXXX) || exit 1
    fstab_temp=$(mktemp /target/etc/.fstab.XXXXXX) || exit 1
    dd if=/dev/zero of="$swap_temp" bs=1048576 count="$1" || exit 1
    in-target mkswap "/${swap_temp##*/}" || exit 1
    cp -p "$fstab" "$fstab_temp" || exit 1
    printf '\n/swapfile none swap sw 0 0\n' >> "$fstab_temp" || exit 1
    ln "$swap_temp" "$swapfile" || exit 1
    if ! mv -f "$fstab_temp" "$fstab"; then
        rm -f "$swapfile"
        exit 1
    fi
)

swapfile_prompt() {
    local max_size memory_mib suggested_size size

    rm -f "$requested_size" || return 1

    # Leave a previously configured swap file alone when finish-install is retried.
    if [ -f "$swapfile" ] &&
        grep -Eq '^[[:space:]]*/swapfile[[:space:]]+[^[:space:]]+[[:space:]]+swap([[:space:]]|$)' "$fstab"; then
        return 0
    fi

    db_x_loadtemplatefile /cdrom/OEM/swapfile.templates netinst-customizer || return 1
    db_capb backup || return 1
    while true; do
        db_input high "$enable_question" || [ "$?" -eq 30 ] || return 1
        db_go || return 0
        db_get "$enable_question" || return 1
        [ "$RET" = true ] || return 0

        max_size=$(available_swap_mib) || break
        [ "${max_size:-0}" -gt 0 ] || break
        memory_mib=$(awk '/^MemTotal:/ { print int($2 / 1024); exit }' /proc/meminfo)
        if [ "${memory_mib:-0}" -lt 1024 ]; then
            suggested_size=512
        elif [ "$memory_mib" -lt 1536 ]; then
            suggested_size=1024
        elif [ "$memory_mib" -lt 8192 ]; then
            suggested_size=2048
        else
            suggested_size=4096
        fi
        if [ "$max_size" -lt "$suggested_size" ]; then
            suggested_size=$max_size
        fi

        db_subst "$size_question" MAX_SIZE "$max_size" || return 1
        db_subst "$size_question" SUGGESTED_SIZE "$suggested_size" || return 1
        db_subst "$invalid_size" MAX_SIZE "$max_size" || return 1
        db_set "$size_question" "$suggested_size" || return 1
        while true; do
            db_fset "$size_question" seen false || return 1
            db_input high "$size_question" || [ "$?" -eq 30 ] || return 1
            db_go || break
            db_get "$size_question" || return 1
            size=$RET
            case "$size" in
                ''|*[!0-9]*) size=0 ;;
            esac
            if [ "$size" -ge 1 ] && [ "$size" -le "$max_size" ]; then
                (umask 077; printf '%s\n' "$size" > "$requested_size")
                return $?
            fi
            db_fset "$invalid_size" seen false || return 1
            db_input critical "$invalid_size" || true
            db_go || true
            db_set "$size_question" "$suggested_size" || return 1
        done
        db_fset "$enable_question" seen false || return 1
    done

    show_failure
}

case "${1:-}" in
    ask)
        swapfile_prompt
        result=$?
        db_capb || true
        exit "$result"
        ;;
    apply)
        [ -f "$requested_size" ] || exit 0
        read -r size < "$requested_size" || exit 1
        rm -f "$requested_size" || exit 1

        # OEM setup and package installation may have used space since the prompt.
        max_size=$(available_swap_mib) || max_size=0
        if ! [ "$size" -ge 1 ] || ! [ "$size" -le "${max_size:-0}" ] ||
            ! create_swapfile "$size"; then
            show_failure
        fi
        ;;
    *)
        exit 2
        ;;
esac
