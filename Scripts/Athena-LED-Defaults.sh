#!/bin/sh

. /lib/functions/system.sh
[ "$(board_name)" = "jdcloud,re-cs-02" ] || exit 0

for color in red green blue; do
	section="athena_status_$color"
	# Keep any settings the user has already applied.
	uci -q get "system.$section" >/dev/null && continue
	uci set "system.$section=led"
	uci set "system.$section.name=Athena $color status"
	uci set "system.$section.sysfs=$color:status"
	uci set "system.$section.trigger=none"
	uci set "system.$section.default=0"
done
uci commit system
