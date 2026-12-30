# AGENTS.md

Guidance for coding agents working in this repository.

## What this is

A personal [Home Manager](https://github.com/nix-community/home-manager) flake (`x86_64-linux` only) that configures one user (`mycroft`) across several machines. There is no application code: every change is a Nix expression or a dotfile that Nix links into `$HOME`. Remote: `github.com/mycroft/nix-home-env`.

This checkout lives in `~/dev/nix-home-env`. It is the source of the tools the other `~/dev` projects expect (`conftest`, `kustomize`, `kubectl`, `tea`, `just`, `mise`, …): when one is missing, add it to `home.packages` in `home.nix` rather than installing it ad hoc.

## Commands

`.mise.toml` wraps the usual commands; `HM_HOST` defaults to `hostname -s`.

```sh
mise run install      # home-manager switch --flake ".#$HM_HOST"
mise run bootstrap    # first install: nix run github:nix-community/home-manager -- switch --flake ".#$HM_HOST" -b backup
mise run fmt          # nix fmt (nixfmt)
mise run check        # nix flake check
mise run update       # nix flake update
mise run generations  # home-manager generations
```

`nix develop` enters the dev shell, which installs the Git pre-commit hook (`.pre-commit-config.yaml` is generated and gitignored).

### Verifying a change

There are no tests, and **`nix flake check` does not evaluate any host**: its only check is the nixfmt hook, and it does not descend into `legacyPackages`. A broken module still passes it. Evaluate the hosts explicitly:

```fish
for h in mycroft moonstone glitter quantum relax nee coldsleep devvm
  nix eval --raw ".#legacyPackages.x86_64-linux.homeConfigurations.$h.activationPackage.drvPath"; or echo "FAILED: $h"
end
```

(That loop is fish, the user's shell. If your shell tool runs bash, write it as `for h in …; do …; done`; commands you hand to the user should stay fish.) Evaluating does not build anything. To build without switching, use `nix build ".#legacyPackages.x86_64-linux.homeConfigurations.<host>.activationPackage" --no-link`. Only `home-manager switch` applies a change, and that is the user's call: don't switch on their behalf unless asked.

The evaluation warnings `stdenv.isLinux/isDarwin is deprecated` come from the rust-overlay that the `herdr` input pins for itself, not from this repo.

`.github/workflows/update-flake.yml` only opens a PR that bumps `flake.lock`. It is `workflow_dispatch`-only and runs no checks, so evaluate the hosts before merging one.

## Architecture

### Host dispatch (`flake.nix`)

One `homeConfigurations.<host>` per machine, under `legacyPackages` rather than `packages` (the comment in `flake.nix` explains why). Nothing auto-discovers hostnames: adding a host means adding an entry here, plus its key in `nix/ssh-keys.nix`.

| Host | Modules | Notes |
|------|---------|-------|
| `mycroft`, `moonstone` | `modules` (= `./home.nix`) | moonstone is the headless AI node |
| `glitter`, `quantum`, `coldsleep` | `swayWaybarModules` | |
| `nee` | `swayWaybarModules` | sets `commonVars.ELECTRON_OZONE_PLATFORM_HINT` |
| `relax` | `swayWaybarModules` + `./modules/restic` | hourly restic backup of `~/.claude` (see `docs/restic.md`) |
| `devvm` | `devvm.nix` | not a machine: profile of the disposable VMs built by [devvm](https://git.mkz.me/mycroft/devvm) |

`swayWaybarModules` = base + `clipboard-applet`, `lock-indicator`, `power-module`, `sway-waybar`.

Everything a module needs from the flake comes through `extraSpecialArgs`: `username`, `homeDirectory`, `hostname`, `commonVars` (extra session variables), `helmfile` (from the pinned `nixpkgs-helmfile` input), `pkgsTools` (from the pinned `nixpkgs-tools` input, see below), `herdrPackage`, `makiPackage`, and `skillSources` (the skill repositories, for `modules/agent-skills`). Modules read them as `specialArgs.<name>`.

### Module wiring

`base.nix` holds what every host and the `devvm` VMs share: common packages and `programs.*`. It must not need a secret, a desktop or the homelab, nor set `nixpkgs.*` (devvm uses `useGlobalPkgs`). `devvm.nix` adds what only the VMs need; the devvm flake reads it through the `devvm` output of `flake.nix`.

`home.nix` is the configuration of the real hosts, on top of `base.nix`: packages, session variables, most `programs.*`, and the `xdg.configFile` / `home.file` entries for simple dotfiles. It imports the base modules through `imports = lib.concatMap import [ ./modules ]`. `modules/default.nix` is a plain Nix **list** of paths: commenting a line out disables a module for every host. Modules that only some hosts get (the sway ones, `restic`) are not in that list; `flake.nix` adds them per host.

### Three kinds of directory

- `modules/<name>/default.nix`: a Home Manager module. Most configure an upstream `programs.*` option. Software not in nixpkgs gets an overlay entry that `callPackage`s a derivation from `nix/`.
- `nix/`: package derivations (`asoai`, `clipboard-applet`, `devvm`, `krewfile`, `lock-indicator`, `mmtc`, `otp`, `power-module`, `tlrc`), hand-written Home Manager modules for some of them (`*-hm.nix`, providing `programs.<name>.enable`), and `ssh-keys.nix`.
- `files/`: verbatim dotfiles referenced by `source = ./files/...`. Editing one is the usual way to change behaviour; it still takes a switch to apply.

`mmtc` and `tlrc` (forks whose upstream PRs never merged) and `asoai` are disabled in `modules/default.nix`. `alacritty` is imported but has `enable = false`.

### Packages built from source

The derivations in `nix/` fetch `github:mycroft/…` (or a fork) by tag or commit, except `devvm`, from `git.mkz.me`. A bump means changing `version`/`rev` and then both `hash` and `cargoHash`/`vendorHash`. Set the hash to `lib.fakeHash`, build, and copy the hash from the error. `otp` is the user's own project in `~/dev/otp`, bumped with commits titled `chore(otp): update to vX.Y.Z`; `devvm` (`~/dev/devvm`) likewise.

`otp`, `devvm`, `clipboard-applet`, `lock-indicator`, `power-module` and the `herdr` input are built with `nixpkgs-tools`, a nixpkgs input pinned by revision in `flake.nix`, so that `nix flake update` does not change their toolchain and rebuild them on every host. `krewfile` still follows `nixpkgs`, as does `asoai` (disabled).

**When updating any of these six packages, bump the toolchain in the same change**:

1. Copy the revision `nixpkgs` is locked to into the `nixpkgs-tools` URL in `flake.nix`:

   ```sh
   jq -r '.nodes[.nodes.root.inputs.nixpkgs].locked.rev' flake.lock
   ```

2. Run `nix flake lock` (it only updates the inputs whose URL changed).
3. Build the updated package and evaluate every host (see "Verifying a change").

Bumping the pin rebuilds all six packages, so don't bump it on its own as part of a routine `nix flake update`. That also means `nix flake update` can still rebuild `herdr` when its input moves to a new commit: treat that as a `herdr` update and bump the pin too.

### Shared SSH keys

`nix/ssh-keys.nix` is a list used twice: `modules/ssh` copies it to `~/.ssh/authorized_keys` (mode 600, through an activation script, because sshd rejects key files that resolve into `/nix/store`), and `modules/git` writes it to `~/.config/git/allowed_signers`. The `devvm` VMs sign with a key that `modules/git` adds to `allowed_signers` only: it must never be able to log in. Every host's key must be listed, or commits signed on that host show up unverified on the others. Keys added to `authorized_keys` by hand are lost on the next switch. Never read or touch `~/.ssh/` itself.

### Host-specific dotfiles

`modules/sway-waybar/default.nix` picks per-host files by path existence, with a shared fallback:

- Sway: `files/sway/hosts/<host>.conf`, else `files/sway/hosts/default.conf`, linked to `~/.config/sway/config.d/host.conf` and included by `files/sway/config`.
- Waybar: `files/waybar/hosts/<host>.jsonc`, else `files/waybar/config.jsonc`. The shared file is always linked as `~/.config/waybar/common.jsonc`, and host files `include` it so they only override what differs.
- Dunst: `files/dunst/hosts/<host>.conf` replaces the `lib.mkDefault` dunstrc from `home.nix`, only when the file exists.

Adding a host override is just dropping a file into the right `hosts/` directory. New files must be `git add`ed before Nix sees them: flakes only copy tracked files.

### Agent skills and agent configuration

- `modules/agent-skills` links skills into `~/.agents/skills` (read by Codex, opencode, pi and maki) and `~/.claude/skills` (read by Claude Code), from the flake inputs `mycroft-skills`, `gh-stack`, `superpowers` and `mattpocock-skills`, or from packages (`hunk`, `herdr`, worktrunk). Some skills are per host (`hostSkills`). The build fails if a listed skill has no `SKILL.md`. When adding or removing a skill, update the table in `modules/agent-skills/README.md` too. To try an unpushed skill: `--override-input mycroft-skills ~/dev/skills`.
- Other agents' configuration is plain dotfiles linked from `home.nix`: `files/opencode/opencode.json`, `files/pi/` (`models.json`, `keybindings.json`) and `files/maki/` (maki itself is no longer installed). herdr's agent integrations are left unmanaged on purpose: see `docs/herdr.md`.
- `modules/claude-code` manages `~/.claude/settings.json` with `mutableSettings = true` and `package = null` (Claude Code is the self-updating native install). The keys declared there are merged into the file on each switch. Removing a key from the module does **not** remove it from the file.

## Conventions

- Run `nix fmt` before committing; the pre-commit hook and `nix flake check` fail on unformatted files.
- Commit messages follow Conventional Commits with an optional scope: `feat(git): …`, `fix(ssh): …`, `chore: nix flake update`, `docs(restic): …`.
- Commits are SSH-signed (`modules/git`).
- Non-obvious decisions are explained in comments next to the code (`legacyPackages` in `flake.nix`, `dconf`/primary paste in `home.nix`, the trust-list rationale in `modules/git`, clipboard-applet's startup in its module). Keep that habit.
- `docs/` holds prose for tools that are only partly managed here: `docs/herdr.md` (what herdr state this repo owns, and how its agent integrations are installed) and `docs/restic.md`. Keep them in sync with the modules they describe.
- Secrets never go in the repo. Configuration reads them at runtime from `pass` (e.g. `pass Mkz/atuin-ai-token`, `pass mcp/<service>`) or from hand-made files outside the store (restic's password and env files). Machine-local fish overrides go in the unversioned `~/.config/fish/local.fish`.
