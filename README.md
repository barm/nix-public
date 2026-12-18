# nix-public

The shareable half of my Mac setup: preferences I want on every Mac, with nothing private in it. Settings are
[rig](https://github.com/barm/rig) configs in [Pkl](https://pkl-lang.org). Machine-specific and private settings
live elsewhere and import this repo.

- [`profile/everywhere.pkl`](profile/everywhere.pkl): Caps Lock as Control, key repeat, trackpad and mouse, Finder,
  the Dock (with a screenshots folder), screenshots in `~/Screenshots`, Rectangle with my shortcuts, dark mode and a
  few other preferences.

## Use it on a Mac

Needs rig 0.2.0 or later (see rig's README for the install) and the `pkl` CLI.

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

Rectangle needs the Accessibility permission (System Settings → Privacy & Security → Accessibility), which macOS
doesn't let a program grant. Quit and reopen it after an apply that changes its settings.
