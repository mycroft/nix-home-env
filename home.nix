{
  pkgs,
  lib,
  config,
  specialArgs,
  ...
}:
let
  username = specialArgs.username;
  homeDirectory = specialArgs.homeDirectory;
  helmfile = specialArgs.helmfile;
  herdrPackage = specialArgs.herdrPackage;
  makiPackage = specialArgs.makiPackage;
  locale = "en_US.UTF-8";
  editor = "nvim";

  rustToolChain = pkgs.rust-bin.stable.latest.minimal.override {
    extensions = [
      "clippy"
      "rust-analyzer"
      "rust-docs"
      "rust-src"
      "rustfmt"
    ];
  };

  commonVars = {
    GTK_IM_MODULE = "simple";
    GTK_THEME = "Adwaita:dark";
    GTK2_RC_FILES = "/usr/share/themes/Adwaita-dark/gtk-2.0/gtkrc";
    QT_STYLE_OVERRIDE = "adwaita-dark";
  }
  // specialArgs.commonVars;
in
{
  nixpkgs.config = {
    allowUnfree = true;
  };

  nix = {
    package = pkgs.nixVersions.latest;
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      warn-dirty = false;
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
  };

  imports = lib.concatMap import [ ./modules ];

  home = {
    stateVersion = "23.11";
    inherit username homeDirectory;

    sessionVariables = {
      EDITOR = editor;
      VISUAL = editor;
      EZA_COLORS = "da=36";
      FFSEND_HOST = "https://send.services.mkz.me/";
      KREW_ROOT = "${homeDirectory}/.krew";
      LANG = locale;
      LC_CTYPE = locale;
      LC_ALL = locale;
      DRONE_SERVER = "https://ci.mkz.me";
      PAGER = "less";

      # Could be removed by services.ssh-agent.enable?
      SSH_AUTH_SOCK = "$XDG_RUNTIME_DIR/ssh-agent.socket";

      # shut up, cdk8s
      JSII_SILENCE_WARNING_UNTESTED_NODE_VERSION = "yes";

      # shut up, claude code
      CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY = "1";
    }
    // commonVars;

    packages =
      (with pkgs; [
        # nix related stuff
        nix-eval-jobs
        nixd
        nil
        nixfmt

        # modern unix tools
        bat
        bottom
        eza
        fd
        ripgrep
        dust
        duf
        procs
        doggo # dig alternative; https://github.com/mr-karan/doggo
        htop
        httpie
        curlie
        btop
        delta

        # code: git, gitea, etc.
        tea
        tig
        git-filter-repo
        lazygit
        gitea-cli
        hunk # terminal diff viewer for agent changesets; https://github.com/modem-dev/hunk
        mise
        prek
        devbox

        # code: golang
        gopls
        golangci-lint
        protoc-gen-go
        protoc-gen-go-grpc

        # code: zig
        zig
        zls

        # code: other languages
        pyright

        # code: misc
        cloc
        pre-commit

        # containers tools
        dive
        # hadolint
        notation
        skopeo

        # kubernetes related tools
        kubectl
        kubectx
        krew
        kubernetes-helm
        k9s
        kind
        fluxcd
        kustomize
        operator-sdk
        kubeconform
        nova
        pluto
        argo-rollouts
        conftest
        velero
        kubeseal
        vault-bin

        # kubernetes components tools
        natscli
        cmctl

        # security tools
        nmap
        step-cli
        # semgrep # semgrep-core crashes patchelf 0.19.2 in fixupPhase
        syft
        grype
        trivy
        # zizmor

        # cloud related tools
        rclone
        awscli2
        ssm-session-manager-plugin

        # infra
        opentofu
        terramate
        tflint

        # all other stuff
        unrar
        yq-go
        jq
        # ffsend
        just
        nushell
        glow
        zstd
        bazelisk
        drone-cli
        yamlfmt
        # glances # Cross-platform curses-based monitoring tool
        tealdeer
        # silicon # Create beautiful image of your source code
        dyff
        zola
      ])
      ++ [
        rustToolChain
        helmfile
        herdrPackage
      ];
  };

  programs = {
    home-manager.enable = true;

    starship = {
      enable = false;
      enableFishIntegration = true;
      settings = {
        add_newline = false;
        gcloud = {
          disabled = true;
        };
        kubernetes = {
          disabled = false;
        };
      };
    };

    fzf = {
      enable = true;
      enableFishIntegration = true;
      # ctrl+r belongs to atuin; keep fzf for the file widget and completion.
      historyWidget.command = "";
    };

    # Owns ctrl+r; the up arrow stays fish's prefix history search.
    atuin = {
      enable = true;
      enableFishIntegration = true;
      flags = [ "--disable-up-arrow" ];
      settings = {
        # Self-hosted server on the tailnet; log in with `atuin login`.
        sync_address = "https://atuin.merino-tiaki.ts.net";
        theme.name = "marine";
        # Enter runs the selected command, tab edits it (atuin's default for new installs).
        enter_accept = true;
        # Set explicitly: when unset, the first `?` asks and writes the answer into the
        # read-only config.toml. The api_token comes from pass, see below.
        ai = {
          enabled = true;
          endpoint = "https://atuin-ai.services.mkz.me";
        };
      };
    };

    # atuin's `?` key (on an empty prompt) runs `atuin ai inline`. Wrap that handler to hand it
    # the atuin-ai-server token from pass, without exporting it to the whole shell. Wrapping
    # `atuin` itself would break its hooks: fish cannot background a function, which the
    # `atuin history end ... &; disown` hook relies on. Sourced after atuin's own init.
    fish.interactiveShellInit = lib.mkAfter ''
      function _atuin_ai_question_mark_with_token
          set -l buf (commandline -b)
          if test -z "$buf" -o "$buf" = "?"
              set -fx ATUIN_AI__API_TOKEN (pass Mkz/atuin-ai-token | head -1)
          end
          _atuin_ai_question_mark
      end
      bind "?" _atuin_ai_question_mark_with_token
    '';

    go = {
      enable = true;
      env = {
        GOPRIVATE = [
          "git.mkz.me"
        ];
        GOPATH = "${config.home.homeDirectory}/.local/go";
        GOBIN = "${config.home.homeDirectory}/.local/go/bin";
      };
    };

    zoxide = {
      enable = true;
      enableFishIntegration = true;
    };

    direnv = {
      enable = true;
      stdlib = ''
        # Make every .envrc under /work inherit /work/.envrc, so entering a
        # project does not drop the work environment. Kept here (machine-local)
        # instead of committing source_up in each project repository.
        #
        # direnv sources this file but does not watch it, so edits would not
        # invalidate already-loaded environments. Watch it explicitly.
        watch_file "''${DIRENV_CONFIG:-''${XDG_CONFIG_HOME:-$HOME/.config}/direnv}/direnvrc"

        case "$PWD" in
          /work/*) source_up_if_exists ;;
        esac
      '';
    };

    jujutsu = {
      enable = true;
      settings = {
        user = {
          email = "pm@mkz.me";
          name = "Patrick MARIE";
        };
      };
    };

    granted = {
      enable = true;
      enableFishIntegration = true;
      package = pkgs.granted;
    };

    lsd = {
      enable = true;
      enableFishIntegration = true;
      settings = {
        icons = {
          when = "never";
        };
        sorting = {
          dir-grouping = "first";
        };
        date = "+%y/%m/%d %H:%M";
        literal = true;
        size = "bytes";
      };
    };

    password-store = {
      enable = true;
      settings = {
        PASSWORD_STORE_DIR = "${config.home.homeDirectory}/.sync/private/store";
        PASSWORD_STORE_GENERATED_LENGTH = "32";
      };
    };

    worktrunk = {
      enable = true;
      enableFishIntegration = true;
      # Only for the status line: the hooks and skills already come from the
      # worktrunk plugin linked by modules/agent-skills.
      claudeCodeIntegration = {
        enable = true;
        worktreeHooks = false;
        activityTrackingHooks = false;
        switchCreateSkill = false;
      };
    };
  };

  services.gpg-agent = {
    enable = true;
    pinentry = {
      package = pkgs.pinentry-curses;
    };
    defaultCacheTtl = 31536000;
    maxCacheTtl = 31536000;
    extraConfig = ''
      auto-expand-secmem
    '';
  };

  services.home-manager = {
    autoExpire = {
      enable = true;
      frequency = "weekly";
      store = {
        cleanup = true;
        options = "--delete-older-than 30d";
      };
      timestamp = "-15 days";
    };
  };

  # X11 related configuration goes here as i3wm/gdm does not read .xprofile or .xinitrc.
  # It is required to set them here so they are used in xdg-desktop-portal-gtk which is started by
  # systemd on login with nix session env. vars. are not loaded yet.
  systemd.user.sessionVariables = commonVars;

  # org.gnome.desktop.interface defaults gtk-enable-primary-paste to false in
  # the upstream schema. Where xdg-desktop-portal-gtk runs, it serves that value
  # to every GTK4 app, which disables middle-click paste in Ghostty. Hosts
  # without that portal fall back to GTK's own default and are unaffected, which
  # is why this only bites on some machines.
  dconf.settings = {
    "org/gnome/desktop/interface" = {
      color-scheme = "prefer-dark";
      gtk-enable-primary-paste = true;
    };
  };

  xdg.configFile = {
    "dunst/dunstrc" = {
      source = lib.mkDefault ./files/dunst/dunstrc;
    };
    "fontconfig/fonts.conf" = {
      source = ./files/fontconfig/fonts.conf;
    };
    "ghostty/config" = {
      source = ./files/ghostty/config;
    };
    "hypr" = {
      source = ./files/hypr;
      recursive = true;
    };
    "herdr/config.toml" = {
      source = ./files/herdr/config.toml;
    };
    # herdr-app itself is installed outside Nix. keys.json is the app's complete key table:
    # bindings missing here are unbound, there is no fallback to the defaults.
    # On Linux (herdr-app 0.1.18) ctrl+shift keys only match as "shift-ctrl-<key>", not the
    # documented "ctrl-shift-<key>".
    "herdr-app/keys.json" = {
      source = ./files/herdr-app/keys.json;
    };
    # Linked file by file: herdr-app writes its own type files into each mod folder.
    "herdr-app/mods/new-space-here/main.js" = {
      source = ./files/herdr-app/mods/new-space-here/main.js;
    };
    "herdr-app/mods/new-space-here/mod.json" = {
      source = ./files/herdr-app/mods/new-space-here/mod.json;
    };
    "opencode/opencode.json" = {
      source = ./files/opencode/opencode.json;
    };
    "maki/providers.toml" = {
      source = ./files/maki/providers.toml;
    };
    "maki/init.lua" = {
      source = ./files/maki/init.lua;
    };
  };

  xdg.userDirs.download = "${config.home.homeDirectory}/.downloads";

  # Not sure this is even used on arch-linux
  # TODO: To re-use commonVars
  xsession = {
    enable = true;
    profilePath = ".xprofile";
    profileExtra = ''
      # export GTK_THEME=Adwaita:dark
      # export GTK2_RC_FILES=/usr/share/themes/Adwaita-dark/gtk-2.0/gtkrc
      # export QT_STYLE_OVERRIDE=adwaita-dark
    '';
  };

  home.file.".local/bin/mount-obsidian.sh" = {
    source = ./files/scripts/mount-obsidian.sh;
    executable = true;
  };

  home.file.".local/bin/send-torrent.sh" = {
    source = ./files/scripts/send-torrent.sh;
    executable = true;
  };

  home.file.".pi/agent/models.json" = {
    source = ./files/pi/models.json;
  };

  # Some terminals send shift+enter as ESC + Enter, which pi reads as alt+enter
  # and submits. Make alt+enter a newline too, and queue follow-ups with ctrl+q.
  home.file.".pi/agent/keybindings.json" = {
    source = ./files/pi/keybindings.json;
  };

  home.file.".granted/config.template" = {
    source = ./files/granted/config;
    onChange = ''
      rm -f ${config.home.homeDirectory}/.granted/config
      cp ${config.home.homeDirectory}/.granted/config.template ${config.home.homeDirectory}/.granted/config
      chmod u+w ${config.home.homeDirectory}/.granted/config
    '';
  };
}
