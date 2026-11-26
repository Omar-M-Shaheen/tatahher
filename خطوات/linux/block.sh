#!/usr/bin/env bash
set -euo pipefail

# 1. Path to your domain list (or pass it as the first argument)
LIST="${1:-./final.txt}"
HOSTS="/etc/hosts"
START="### Active Adult Domains Block ###"
END="### End Adult Domains Block ###"

die() { echo "Error: $*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "run this with sudo."
[[ -r $LIST ]] || die "cannot read the domain list at $LIST"

if grep -qF "$START" "$HOSTS"; then
    echo "The blocklist is already installed in $HOSTS."
    exit 0
fi

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

echo "Formatting the domain list..."
# Handles Windows line endings, a UTF-8 BOM, comments, blank lines,
# lists already in "0.0.0.0 domain" format, and duplicates
awk '
    NR == 1 { sub(/^\357\273\277/, "") }
    { sub(/\r$/, ""); sub(/#.*/, "") }
    NF == 0 { next }
    {
        d = tolower($NF)
        if (d ~ /^[a-z0-9_-]+(\.[a-z0-9_-]+)+$/ && d ~ /[a-z]/ &&
            d != "localhost.localdomain") {
            # block both the bare name and the www version
            sub(/^www\./, "", d)
            if (d ~ /\./ && !seen[d]++) {
                print "0.0.0.0 " d
                print "0.0.0.0 www." d
            }
        }
    }
' "$LIST" > "$tmp"

count=$(wc -l < "$tmp")
(( count > 0 )) || die "no valid domains found in $LIST"

backup="$HOSTS.bak.$(date +%Y%m%d-%H%M%S)"
cp -p "$HOSTS" "$backup"
echo "Backup saved to $backup"

# One bulk append; keeps the file's owner and permissions
{ printf '\n%s\n' "$START"; cat "$tmp"; printf '%s\n' "$END"; } >> "$HOSTS"
echo "Success! $count entries added to $HOSTS."

# Flush DNS caches, if a caching service is running
if systemctl is-active --quiet systemd-resolved; then
    resolvectl flush-caches && echo "Flushed systemd-resolved cache."
fi
if systemctl is-active --quiet nscd; then
    nscd -i hosts && echo "Flushed nscd cache."
fi

echo "Done. Restart your browser."
