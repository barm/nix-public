# nix-public

Building blocks for setting up Macs with [Nix](https://nixos.org), [nix-darwin](https://github.com/nix-darwin/nix-darwin)
and [rig](https://github.com/barm/rig). Nothing here configures a machine by itself: your own config imports what it
wants and switches it on.

## Packages

| Package | What it is |
|---|---|
| `rig` | rig, from its GitHub release |
| `sapling` | Sapling (`sl`), from Meta's release build |
| `kicad-cli` | puts the installed KiCad app's command on `PATH` |
| `matter-server` | the Open Home Foundation's Matter server, for Home Assistant; nixpkgs has it for Linux only |

```sh
nix profile install "https://github.com/barm/nix-public/archive/main.tar.gz#rig"
```

The archive URL is needed because this is a SHA-256 git repository, which Nix's `github:` shorthand can't pin.

## nix-darwin modules

Import them from `darwinModules`; each does nothing until its option is set.

| Module | Option | What it does |
|---|---|---|
| `matter-server` | `services.matter-server.enable` | run the Matter server at boot, for Home Assistant on the same Mac |
| `power` | `power.startWhenConnected` | start up when power is connected, also after a normal shutdown |
| `silent-audio` | `silentAudio.enable` | never play sound, startup chime included (BlackHole as the output) |
| `tailscale` | `tailscaleServices` | the Tailscale Services this Mac hosts, set up at boot |
| `screen-sharing` | `screenSharing.warnWhenOff` | warn on every switch while Screen Sharing is off |

```nix
inputs.nix-public.url = "tarball+https://github.com/barm/nix-public/archive/<commit>.tar.gz";

# in a nix-darwin configuration
imports = [ nix-public.darwinModules.silent-audio ];
silentAudio.enable = true;
```

## rig modules

In [`rig/`](rig), one [Pkl](https://pkl-lang.org) class per file. The options are documented in each file.

| Class | What it does |
|---|---|
| `shell.Shell` | `~/.zshrc` with plugins, aliases and a starship prompt |
| `menuBarHostname.MenuBarHostname` | the Mac's name in the menu bar, through SwiftBar |
| `unnaturalScrollWheels.UnnaturalScrollWheels` | traditional scrolling for mouse wheels, natural for the trackpad |
| `vicinae.Vicinae` | the Vicinae launcher, optionally in place of Spotlight |
| `lockAtLogin.LockAtLogin` | log in automatically, then lock the screen |
| `loginItem.LoginItem` | open an app at every login |
| `antigravity.Antigravity` | the Antigravity CLI, `agy` |

```pkl
amends "modulepath:/rig/Machine.pkl"
import "path/to/nix-public/rig/shell.pkl"

resources {
  new shell.Shell { aliases { ["gst"] = "git status" } }
}
```

Import them by file path from a clone, not by URL: Pkl does not let a module fetched over HTTPS import rig's built-in
library.

- **`Shell`** replaces `~/.zshrc`; rig backs up the old one, and puts it back if you remove the class.
- **`MenuBarHostname`:** open SwiftBar once after the first apply, or log out and in.
- **`UnnaturalScrollWheels`** and pasting from **`Vicinae`** need the Accessibility permission (System Settings →
  Privacy & Security → Accessibility), which macOS doesn't let a program grant.
