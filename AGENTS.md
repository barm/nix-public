# nix-public

A library of building blocks for Macs: packages, nix-darwin modules and rig modules. README.md lists them.

- **It never configures a machine.** A module does nothing until its option is set or its class is used. Anything a
  person would choose (shortcuts, aliases, which programs, labels) is an option with a neutral default; the owner's
  choices live in a private config that uses this repo. Don't wrap a setting nix-darwin or rig already has.
- **It is public.** Never name a private repo, host, network address or home path, in files, commit messages or pull
  requests.
- **Moving something here must not change what the Macs build:** compare the system's store path, and rig's evaluated
  resources, before and after.
