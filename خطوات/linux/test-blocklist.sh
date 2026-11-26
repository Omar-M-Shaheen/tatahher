#!/usr/bin/env bash
# Usage: bash test-blocklist.sh [list] [parallel_jobs]
set -euo pipefail
export LC_ALL=C

LIST="${1:-./optimized_adult_list.txt}"
JOBS="${2:-50}"
[[ -r $LIST ]] || { echo "Error: cannot read $LIST" >&2; exit 2; }
for cmd in curl getent timeout xargs awk; do
    command -v "$cmd" >/dev/null || { echo "Error: $cmd is not installed" >&2; exit 2; }
done

check() {
    local d=$1 start=$EPOCHREALTIME ips end ms real port scheme t status=BLOCKED
    ips=$(timeout 5 getent ahosts "$d" | awk '{print $1}' | sort -u | paste -sd, -) || true
    end=$EPOCHREALTIME
    ms=$(awk -v a="$start" -v b="$end" 'BEGIN { printf "%.1f", (b - a) * 1000 }')

    # Any address other than the sinkhole means the lookup was not blocked
    real=$(tr ',' '\n' <<<"$ips" | grep -vxE '0\.0\.0\.0|::|' || true)

    # Try to connect on both web ports; headers only, no page content is downloaded.
    # time_connect > 0 means TCP connected, even if HTTP or TLS failed afterwards.
    port=no
    for scheme in https http; do
        t=$(curl -q -sIk --noproxy '*' --connect-timeout 3 --max-time 6 \
                 -o /dev/null -w '%{time_connect}' "$scheme://$d/" 2>/dev/null) || true
        if awk -v t="${t:-0}" 'BEGIN { exit !(t > 0) }'; then port=yes; break; fi
    done

    if   [[ -z $ips ]];                  then status=NO_ANSWER
    elif [[ -n $real && $port == yes ]]; then status=REACHABLE
    elif [[ -n $real ]];                 then status=NOT_BLOCKED
    elif [[ $port == yes ]];             then status=LOCAL_SERVER
    fi
    # A single short printf keeps parallel output lines intact
    printf '%s\t%s\t%s\t%s\n' "$status" "$d" "${ips:--}" "$ms"
}
export -f check

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Same cleanup as the installer, including both www and non-www names
awk '
    NR == 1 { sub(/^\357\273\277/, "") }
    { sub(/\r$/, ""); sub(/#.*/, "") }
    NF == 0 { next }
    {
        d = tolower($NF)
        if (d ~ /^[a-z0-9_-]+(\.[a-z0-9_-]+)+$/ && d ~ /[a-z]/ && d != "localhost.localdomain") {
            sub(/^www\./, "", d)
            if (d ~ /\./ && !seen[d]++) { print d; print "www." d }
        }
    }
' "$LIST" > "$work/domains"

total=$(wc -l < "$work/domains")
(( total > 0 )) || { echo "Error: no valid domains in $LIST" >&2; exit 2; }

report="blocklist-report-$(date +%Y%m%d-%H%M%S).tsv"
echo "Testing $total names with $JOBS parallel jobs..."
start=$EPOCHREALTIME

xargs -P "$JOBS" -n 1 bash -c 'check "$1"' _ < "$work/domains" |
    awk -v total="$total" '
        { print; fflush() }
        NR % 100 == 0 || NR == total { printf "\r%d/%d", NR, total > "/dev/stderr" }
    ' > "$work/results"
echo >&2
end=$EPOCHREALTIME

{ printf 'status\tdomain\taddresses\tlookup_ms\n'; sort "$work/results"; } > "$report"

awk -F'\t' -v total="$total" -v secs="$(awk -v a="$start" -v b="$end" 'BEGIN { print b - a }')" '
    { n[$1]++; sum += $4; if ($4 > max) max = $4 }
    END {
        printf "\n===== Results =====\n"
        split("BLOCKED REACHABLE NOT_BLOCKED LOCAL_SERVER NO_ANSWER", k, " ")
        for (i = 1; i <= 5; i++) printf "%-13s %d\n", k[i], n[k[i]]
        printf "\nTested:      %d of %d\n", NR, total
        printf "Pass rate:   %.2f%%\n", 100 * n["BLOCKED"] / total
        printf "Total time:  %.1f s (%.0f names/s)\n", secs, NR / secs
        printf "Lookup time: avg %.1f ms, max %.1f ms (under parallel load)\n", sum / NR, max
    }
' "$work/results"
echo "Full report: $report"

# Exit 0 only if every name passed
[[ $(grep -c '^BLOCKED' "$work/results" || true) -eq $total ]]
