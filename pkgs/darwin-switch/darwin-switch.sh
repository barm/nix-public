usage() {
  cat <<'USAGE'
Build a Mac's nix-darwin system from the flake in this repo, show what changes, ask, activate.

  darwin-switch [--hostname MAC] [--config NAME]

  --hostname MAC   which Mac to switch; default: this one. Another Mac is built here, sent over SSH and activated
                   there, and gets only what is committed and on the default branch. A plain name is reached as
                   MAC.local; anything with a dot or a user (user@studio.example) is used as it is.
  --config NAME    which darwinConfigurations entry it gets; default: the one with the Mac's own name

An optional darwin-switch.json at the top of the repo:

  { "githubTokenCommand": "...",   prints a GitHub token, for private inputs
    "afterSwitch": "..." }         runs here once the Mac has this system, with its name in $DARWIN_SWITCH_HOSTNAME and,
                                   for another Mac, what to give ssh in $DARWIN_SWITCH_ADDRESS

Undo, on the Mac itself: sudo darwin-rebuild --rollback
USAGE
}

here=$(scutil --get LocalHostName)
host=$here
config=
while [ $# -gt 0 ]; do
  case "$1" in
    --hostname|--config) [ -n "${2:-}" ] || die "$1 needs a value" ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 1 ;;
  esac
  case "$1" in
    --hostname) host=$2 ;;
    --config) config=$2 ;;
  esac
  shift 2
done
case "$host" in
  "$here"|"$here.local") host=$here; address= ;;
  *.*|*@*) address=$host; host=${host#*@}; host=${host%%.*} ;;
  *) address=$host.local ;;
esac

# on COMMAND: run it on that Mac, as you. on_input COMMAND: the same, with this script's input. Only where that is
# wanted: ssh would otherwise swallow the answer to the question below.
on_input() { if [ -n "$address" ]; then ssh -o ConnectTimeout=10 "$address" "$1"; else sh -c "$1"; fi; }
on() { on_input "$1" < /dev/null; }

if [ -n "$address" ]; then
  [ -z "$(git status --porcelain)" ] || die "uncommitted changes here; another Mac only gets what is merged"
  branch=$(git symbolic-ref -q --short refs/remotes/origin/HEAD || echo origin/main)
  git fetch -q origin "${branch#origin/}"
  [ "$(git rev-parse HEAD)" = "$(git rev-parse "$branch")" ] \
    || die "not on the latest $branch; run: git switch ${branch#origin/} && git pull"
  name=$(on 'scutil --get LocalHostName') || die "can't reach $address"
  # A name can lead to another Mac than the one meant. With --config you said yourself what it should get.
  [ -n "$config" ] || [ "$name" = "$host" ] \
    || die "the Mac at $address is called $name, not $host; to switch it anyway, say what it gets with --config"
fi
config=${config:-$host}
token_command=$(setting githubTokenCommand)
[ -z "$token_command" ] || github_token "$token_command"
entries=$(nix eval --raw "path:$work/src#darwinConfigurations" \
  --apply 'c: builtins.concatStringsSep "\n" (builtins.attrNames c)') || die "can't read the flake's darwinConfigurations"
printf '%s\n' "$entries" | grep -qxF -- "$config" \
  || die "no configuration named $config; choose one with --config: $(printf '%s' "$entries" | tr '\n' ' ')"

nix build "path:$work/src#darwinConfigurations.$config.system" --out-link "$work/result" -L
sys=$(readlink "$work/result")

# The commit each Mac was last switched to, kept in this clone.
seen=refs/darwin-switch/$host
switched() {
  git update-ref "$seen" HEAD
  local after
  after=$(setting afterSwitch)
  [ -z "$after" ] || DARWIN_SWITCH_HOSTNAME=$host DARWIN_SWITCH_ADDRESS=$address sh -c "$after"
}

if [ "$(on 'readlink /run/current-system')" = "$sys" ]; then
  echo "$host already runs this system; nothing to switch."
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

  # The old text files (service plists, scripts), from that Mac, to show which lines changed.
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
[ -s "$work/old" ] || die "couldn't list what $host runs now"
as=; [ "$config" = "$host" ] || as=", as $config"
echo "Changes on $host$as (- removed, + added, ~ rebuilt, same version):"
changes
echo
printf 'Activate %s on %s? [y/N] ' "$sys" "$host"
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
[ "$(on 'readlink /run/current-system')" = "$sys" ] || die "$host is not running the new system"
echo "$host now runs $sys."
switched
