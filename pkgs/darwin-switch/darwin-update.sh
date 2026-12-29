usage() {
  cat <<'USAGE'
Move the flake's inputs to newer versions. Changes only flake.lock (and archive links in flake.nix); then switch.

  darwin-update [INPUT...]     all inputs, or only these

Reads githubTokenCommand from darwin-switch.json, like darwin-switch.
USAGE
}

inputs=()
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    -*) usage >&2; exit 1 ;;
    *) inputs+=("$1"); shift ;;
  esac
done

token_command=$(setting githubTokenCommand)
[ -z "$token_command" ] || github_token "$token_command"

known=$(nix eval --impure --raw --expr \
  "builtins.concatStringsSep \"\\n\" (builtins.attrNames (import $work/src/flake.nix).inputs)") \
  || die "can't read the flake's inputs"
for i in ${inputs[@]+"${inputs[@]}"}; do
  printf '%s\n' "$known" | grep -qxF -- "$i" || die "no input named $i; there are: $(printf '%s' "$known" | tr '\n' ' ')"
done

# A SHA-256 repo on GitHub can only be pinned by an archive link with the commit in it, which Nix can't move by itself:
#   NAME.url = "tarball+https://github.com/OWNER/REPO/archive/COMMIT.tar.gz";
sed -nE 's|^[[:space:]]*(inputs\.)?([A-Za-z0-9_-]+)\.url = "(tarball\+)?(https://github\.com/[^/]+/[^/]+)/archive/([0-9a-f]{40,64})\.tar\.gz".*|\2 \4 \5|p' \
  flake.nix > "$work/archives"
while read -r name url old; do
  if [ ${#inputs[@]} -gt 0 ] && ! printf '%s\n' "${inputs[@]}" | grep -qxF -- "$name"; then continue; fi
  new=$(git ls-remote "$url.git" HEAD | cut -f1)
  [ ${#new} = ${#old} ] || die "couldn't read the latest commit of $url"
  [ "$new" != "$old" ] || continue
  sed "s|/archive/$old\\.|/archive/$new.|" "$work/src/flake.nix" > "$work/flake.nix"
  cat "$work/flake.nix" > "$work/src/flake.nix"
done < "$work/archives"

nix flake update --flake "path:$work/src" ${inputs[@]+"${inputs[@]}"}

changed=
for f in flake.nix flake.lock; do
  cmp -s "$work/src/$f" "$f" || { cat "$work/src/$f" > "$f"; changed="$changed $f"; }
done
if [ -n "$changed" ]; then echo "Updated:$changed. Switch to try it, then commit."; else echo "Already up to date."; fi
