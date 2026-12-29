usage() {
  cat <<'USAGE'
Build a Mac's nix-darwin system from the flake in this repo, show what changes, ask, activate.

  darwin-switch [--target MAC] [--address HOST] [--github-token-command COMMAND]

  --target MAC     which darwinConfigurations entry; default: this Mac, by its local hostname. Another Mac is built
                   here, sent over SSH and activated there, and gets only what is committed and on the default branch.
  --address HOST   how SSH reaches the other Mac; default: MAC.local
  --github-token-command COMMAND   prints a GitHub token, for private inputs

Undo, on the Mac itself: sudo darwin-rebuild --rollback
USAGE
}

here=$(scutil --get LocalHostName)
target=$here
address=
while [ $# -gt 0 ]; do
  case "$1" in
    --target|--address|--github-token-command) [ $# -ge 2 ] || die "$1 needs a value" ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 1 ;;
  esac
  case "$1" in
    --target) target=$2 ;;
    --address) address=$2 ;;
    --github-token-command) github_token "$2" ;;
  esac
  shift 2
done
if [ "$target" = "$here" ]; then address=; else address=${address:-$target.local}; fi

# on COMMAND: run it on the target Mac, as you. on_input COMMAND: the same, with this script's input. Only where that is
# wanted: ssh would otherwise swallow the answer to the question below.
on_input() { if [ -n "$address" ]; then ssh "$address" "$1"; else sh -c "$1"; fi; }
on() { on_input "$1" < /dev/null; }

if [ -n "$address" ]; then
  [ -z "$(git status --porcelain)" ] || die "uncommitted changes here; another Mac only gets what is merged"
  branch=$(git symbolic-ref -q --short refs/remotes/origin/HEAD || echo origin/main)
  git fetch -q origin "${branch#origin/}"
  [ "$(git rev-parse HEAD)" = "$(git rev-parse "$branch")" ] \
    || die "not on the latest $branch; run: git switch ${branch#origin/} && git pull"
  on true || die "can't reach $address"
fi

nix build "path:$work/src#darwinConfigurations.$target.system" --out-link "$work/result" -L
sys=$(readlink "$work/result")

# The commit each Mac was last switched to, kept in this clone.
seen=refs/darwin-switch/$target
switched() { git update-ref "$seen" HEAD; }

if [ "$(on 'readlink /run/current-system')" = "$sys" ]; then
  echo "$target already runs this system; nothing to switch."
  switched
  exit 0
fi

if since=$(git rev-parse -q --verify "$seen") && [ -n "$(git log --format=%h "$since..HEAD")" ]; then
  echo "Committed since the last switch:"
  git log --format='  %s' "$since..HEAD"
  echo
fi

# What changes, from the two systems' lists of store paths.
names() { sed -E 's|^/nix/store/[a-z0-9]{32}-||' "$1" | sort -u; }
# only NAME LIST: the path in LIST with this name, or nothing if there are several.
only() { awk -v n="$1" 'substr($0, 45) == n { p = $0; c++ } END { if (c == 1) print p }' "$2"; }
# readable FILE: its text to compare. Hashes are cut short, and in a plist every value is on one line with its key.
readable() {
  sed -E 's|(/nix/store/[a-z0-9]{6})[a-z0-9]{26}-|\1…-|g' "$1" | case "$1" in
    *.plist)
      awk '{ sub(/^[ \t]+/, "") }
        /^<key>/ { gsub(/<\/?key>/, ""); key = $0; next }
        /^<(string|integer|real|date|data)>/ { gsub(/^<[a-z]+>|<\/[a-z]+>(<\/plist>)?$/, ""); print key ": " $0; next }
        /^<(true|false)\/>/ { gsub(/[<\/>]/, ""); print key ": " $0; next }
        /^<[?!]|^<\/?(plist|dict|array)/ { next }
        { print }' | sed 's/&lt;/</g; s/&gt;/>/g; s/&quot;/"/g; s/&amp;/\&/g' ;;
    *) cat ;;
  esac
}
changes() {
  names "$work/old" > "$work/old.names"
  names "$work/new" > "$work/new.names"
  comm -23 "$work/old.names" "$work/new.names" | sed 's/^/  - /'
  comm -13 "$work/old.names" "$work/new.names" | sed 's/^/  + /'

  # Rebuilt: another build, though name and version stayed the same.
  comm -23 "$work/old" "$work/new" > "$work/old.only"
  comm -13 "$work/old" "$work/new" > "$work/new.only"
  cat "$work/old.only" "$work/new.only" > "$work/differ"
  names "$work/differ" | comm -12 - "$work/old.names" | comm -12 - "$work/new.names" > "$work/rebuilt"
  # These wrap everything else, so they always differ: only worth a line when nothing else does.
  if ! grep -Ev '^(darwin-system-.*|etc|launchd|system-path|system-applications)$' "$work/rebuilt" > "$work/shown"; then
    if cmp -s "$work/old.names" "$work/new.names"; then sed 's/^/  ~ /; s/$/ (settings only)/' "$work/rebuilt"; fi
    return 0
  fi

  # The old text files (service plists, scripts), from the target Mac, to show which lines changed.
  while IFS= read -r n; do only "$n" "$work/old.only"; done < "$work/shown" > "$work/fetch"
  mkdir "$work/before"
  on_input 'while IFS= read -r p; do [ ! -f "$p" ] || printf "%s\n" "$p"; done | tar -cPf - -T -' < "$work/fetch" \
    | tar -xf - -C "$work/before" 2>/dev/null || echo "  (couldn't read the old files; names only)"
  while IFS= read -r n; do
    echo "  ~ $n"
    a=$work/before$(only "$n" "$work/old.only")
    b=$(only "$n" "$work/new.only")
    if [ ! -f "$a" ] || [ ! -f "$b" ] || ! grep -qI . "$b"; then continue; fi
    readable "$a" > "$work/a"
    readable "$b" > "$work/b"
    diff -U0 "$work/a" "$work/b" | sed -E '1,2d; /^@@/d; s/^([-+])[[:space:]]*/      \1 /' > "$work/lines" || true
    head -20 "$work/lines"
    more=$(($(wc -l < "$work/lines") - 20))
    [ "$more" -le 0 ] || echo "      … $more more lines"
  done < "$work/shown"
}
nix-store -qR "$sys" | sort -u > "$work/new"
on 'nix-store -qR /run/current-system' | sort -u > "$work/old"
[ -s "$work/old" ] || die "couldn't list what $target runs now"
echo "Changes on $target (- removed, + added, ~ rebuilt, same version):"
changes
echo
printf 'Activate %s on %s? [y/N] ' "$sys" "$target"
read -r ok || ok=
[ "$ok" = y ] || die "Not switched."

if [ -z "$address" ]; then
  nix_env=$(command -v nix-env) # sudo resets PATH
  sudo sh -c "'$nix_env' -p /nix/var/nix/profiles/system --set '$sys' && '$sys/activate'"
else
  # Only root may add unsigned files to the other Mac's store, so send them as one file and import it with the same
  # password that activates. Dependencies come first, as the import needs.
  nix-store -qR "$sys" | on_input 'xargs nix-store --check-validity --print-invalid' > "$work/missing"
  file=$(on 'mktemp "$HOME/.darwin-switch.XXXXXX"')
  trap 'on "rm -f $file"; cleanup' EXIT
  # shellcheck disable=SC2046  # store paths have no spaces
  [ ! -s "$work/missing" ] || nix-store --export $(cat "$work/missing") | ssh -C "$address" "cat > $file"
  bin=/run/current-system/sw/bin
  ssh -t "$address" "sudo sh -c '{ [ ! -s $file ] || $bin/nix-store --import < $file >/dev/null; } \
    && $bin/nix-env -p /nix/var/nix/profiles/system --set $sys && $sys/activate'"
fi
[ "$(on 'readlink /run/current-system')" = "$sys" ] || die "$target is not running the new system"
echo "$target now runs $sys."
switched
