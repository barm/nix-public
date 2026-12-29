# Shared by darwin-switch and darwin-update: runs before each of them.
export PATH="$PATH:/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin:/usr/bin:/bin:/usr/sbin:/sbin"

die() { echo "$1" >&2; exit 1; }
nix() { command nix --extra-experimental-features 'nix-command flakes' "$@"; }

# github_token COMMAND: let Nix fetch private GitHub inputs with the token COMMAND prints, unless it already has one.
github_token() {
  case "${NIX_CONFIG:-}" in *access-tokens*) return 0 ;; esac
  local token
  if token=$(sh -c "$1") && [ -n "$token" ]; then
    export NIX_CONFIG="access-tokens = github.com=$token${NIX_CONFIG:+
$NIX_CONFIG}"
  else
    echo "warning: no GitHub token; private inputs may fail to fetch" >&2
  fi
}

root=$(git rev-parse --show-toplevel) || die "run this in the Git repo with your flake"
cd "$root"
[ -f flake.nix ] || die "no flake.nix in $root"

# setting NAME: its value from the repo's darwin-switch.json, or nothing.
setting() { if [ -f darwin-switch.json ]; then plutil -extract "$1" raw -o - darwin-switch.json 2>/dev/null || true; fi; }
if [ -f darwin-switch.json ]; then
  plutil -convert xml1 -o /dev/null darwin-switch.json || die "darwin-switch.json is not valid JSON"
fi

# Nix can't open a SHA-256 Git repo, so build a plain copy of the working tree: tracked and new files, uncommitted
# edits included, ignored files left out.
work=$(mktemp -d)
cleanup() { rm -rf "$work"; }
trap cleanup EXIT
mkdir "$work/src"
git ls-files -co --exclude-standard | while IFS= read -r f; do if [ -e "$f" ]; then printf '%s\n' "$f"; fi; done \
  | tar -cf - -T - | tar -xf - -C "$work/src"
