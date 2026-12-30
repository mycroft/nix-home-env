# What every machine gets, the devvm images included. Whatever needs a secret, a
# desktop or the homelab belongs in home.nix, which only the real hosts import.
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
  herdrPackage = specialArgs.herdrPackage;
  locale = "en_US.UTF-8";
  editor = "nvim";

  rustToolChain = pkgs.rust-bin.stable.latest.minimal.override {
    extensions = [
      "clippy"
      "rust-analyzer"
    ]
    # 740 MB of offline HTML, too much for a VM image.
    ++ lib.optional (specialArgs.hostname != "devvm") "rust-docs"
    ++ [
      "rust-src"
      "rustfmt"
    ];
  };
in
{
  home = {
    inherit username homeDirectory;

    sessionVariables = {
      EDITOR = editor;
      VISUAL = editor;
      EZA_COLORS = "da=36";
      LANG = locale;
      LC_CTYPE = locale;
      LC_ALL = locale;
      PAGER = "less";

      # shut up, claude code
      CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY = "1";
    };

    packages =
      (with pkgs; [
        # nix related stuff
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
        hunk # terminal diff viewer for agent changesets; https://github.com/modem-dev/hunk
        mise
        prek

        # code: golang
        gopls
        golangci-lint

        # code: other languages
        pyright

        # code: misc
        cloc
        pre-commit

        # all other stuff
        yq-go
        jq
        just
        glow
        zstd
        yamlfmt
        tealdeer
      ])
      ++ [
        rustToolChain
        herdrPackage
      ];
  };

  programs = {
    fzf = {
      enable = true;
      enableFishIntegration = true;
    };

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

  xdg.configFile."herdr/config.toml" = {
    source = ./files/herdr/config.toml;
  };

  # Some terminals send shift+enter as ESC + Enter, which pi reads as alt+enter
  # and submits. Make alt+enter a newline too, and queue follow-ups with ctrl+q.
  home.file.".pi/agent/keybindings.json" = {
    source = ./files/pi/keybindings.json;
  };
}
