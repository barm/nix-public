# nix-public

The shareable half of my Mac setup: preferences I want on every Mac, with nothing private in it. Settings are
[rig](https://github.com/barm/rig) configs in [Pkl](https://pkl-lang.org). Machine-specific and private settings
live elsewhere and import this repo.

- [`flake.nix`](flake.nix): the `tools` package, the command-line tools every Mac gets: git, vim, curl, jq, pkl,
  rig (from its GitHub release), starship and the zsh plugins. Plain Nix, no nix-darwin.
- [`pkgs/bambu-studio`](pkgs/bambu-studio/default.nix): Bambu Studio from its official Mac release, not part of `tools`:
  `nix profile install "https://github.com/barm/nix-public/archive/main.tar.gz#bambu-studio"`.
- [`profile/everywhere.pkl`](profile/everywhere.pkl): Caps Lock as Control, key repeat, trackpad and mouse, Finder,
  the Dock (with a screenshots folder), screenshots in `~/Screenshots`, Rectangle with my shortcuts, zsh with the
  starship prompt (`~/.zshrc`, `~/.config/starship.toml`), the Mac's name in the menu bar (through SwiftBar),
  UnnaturalScrollWheels (traditional scrolling for mouse wheels, natural for the trackpad),
  the Antigravity CLI (`agy`, through Google's installer; it updates itself),
  dark mode and a few other preferences.

## Use it on a Mac

Install [Nix](https://determinate.systems/nix-installer/), then the tools (this includes rig and pkl):

```sh
nix profile install "https://github.com/barm/nix-public/archive/main.tar.gz#tools"
nix profile upgrade --all   # later, to update
```

The archive URL is needed because this is a SHA-256 git repository, which Nix's `github:` shorthand can't pin.
Without Nix, install rig from its releases and pkl separately; the shell part then finds no plugins and skips them.

Then the settings:

```sh
git clone https://github.com/barm/nix-public.git ~/Developer/barm/nix-public
mkdir -p ~/.config/rig
cat > ~/.config/rig/machine.pkl <<'PKL'
amends "modulepath:/rig/Machine.pkl"
import "../../Developer/barm/nix-public/profile/everywhere.pkl"

resources {
  new everywhere.Everywhere {
    // Per-machine changes, for example:
    //   trackpad { speed = 2 }   change one value
    //   mouse = null             leave this part unmanaged
    //   shell { extra = "export EDITOR=vim" }
    //   rectangle { shortcuts { ["maximize"] = new { key = "m"; modifiers { "control"; "command" } } } }
  }
}
PKL
rig plan     # review
rig apply
```

To replace a shortcut, use `= new { ... }`: amending one with `{ ... }` adds to its modifiers instead.

Import the profile by file path from a clone, not by URL: Pkl does not let a module fetched over HTTPS import
rig's built-in library. `git pull` picks up changes; `rig plan` shows what they would do.

The shell part replaces `~/.zshrc` (rig backs up the old one and puts it back if you remove the part); keep
machine-specific lines in `shell { extra = "..." }`, or set `shell = null` to leave your shell alone.

After the first apply, open SwiftBar once (or log out and in) to see the Mac's name in the menu bar.

UnnaturalScrollWheels asks for the Accessibility permission on first launch; it does nothing until granted.

Rectangle needs the Accessibility permission (System Settings → Privacy & Security → Accessibility), which macOS
doesn't let a program grant. Quit and reopen it after an apply that changes its settings.
