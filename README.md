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
| `darwin-switch` | the commands `darwin-switch` and `darwin-update`, see [Switching](#switching) |

```sh
nix profile install "https://github.com/barm/nix-public/archive/main.tar.gz#rig"
```

The archive URL is needed because this is a SHA-256 git repository, which Nix's `github:` shorthand can't pin.

## Switching

For Macs with nix-darwin. Run them in the repo that has your flake:

```sh
darwin-switch                    # build this Mac's system, show what changes, ask, activate
darwin-switch --hostname studio  # the same for another Mac: built here, sent over SSH, activated there
darwin-update                    # newer versions of every flake input; then switch
darwin-update nixpkgs            # only this input
```

The change list has packages added, removed and rebuilt at the same version, and the lines that changed in service
plists and scripts. A Mac gets the `darwinConfigurations` entry with its own name; `--config NAME` picks another one. Another Mac only gets
commits that are on the default branch, and only if it really has the name you gave. Both commands work with SHA-256
repos, which Nix can't open itself, and take `--github-token-command` for private inputs.

They sit on top of the usual commands and share their state:

| Command | Changes |
|---|---|
| `darwin-update` | versions in the lock file, like `nix flake update`; also moves GitHub archive links |
| `darwin-switch` | the whole Mac's setup, like `darwin-rebuild switch`, plus the preview, the question and `--hostname` |
| `darwin-rebuild --rollback`, `--list-generations` | the same system profile, so they work as always |
| `nix profile upgrade` | only your user's own packages; for Macs without nix-darwin |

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
