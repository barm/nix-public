# nix-public

Building blocks for setting up Macs with [Nix](https://nixos.org) and
[nix-darwin](https://github.com/nix-darwin/nix-darwin). Nothing here configures a machine by itself: your own config imports what it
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
repos, which Nix can't open itself.

Install them with `nix-public.packages.aarch64-darwin.darwin-switch` in `environment.systemPackages`. For the first
switch, before they are installed:

```sh
nix run "https://github.com/barm/nix-public/archive/main.tar.gz#darwin-switch"
```

What is particular to your Macs goes in an optional `darwin-switch.json` at the top of the repo:

```json
{
  "githubTokenCommand": "gh auth token",
  "afterSwitch": "scripts/after-switch"
}
```

The first prints a token for private inputs. The second runs once a Mac has the system, with its name in
`$DARWIN_SWITCH_HOSTNAME` and, for another Mac, its SSH address in `$DARWIN_SWITCH_ADDRESS`.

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
| `ups-monitor` | `services.ups-monitor.enable` | shut down when a UPS that another machine watches (a NAS, with NUT) runs low |

```nix
inputs.nix-public.url = "tarball+https://github.com/barm/nix-public/archive/<commit>.tar.gz";

# in a nix-darwin configuration
imports = [ nix-public.darwinModules.silent-audio ];
silentAudio.enable = true;
```

## rig modules

They moved into [rig](https://github.com/barm/rig#modules) itself, since version 0.4.0.
