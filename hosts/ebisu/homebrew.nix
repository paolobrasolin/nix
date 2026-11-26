{
  homebrew = {
    enable = true;
    casks = [
      "alacritty"
      "google-chrome"
      "telegram"
      "dbeaver-community"
      "zotero"
      # "zoom"
      "r-app"
      "rstudio"
      # "lookaway"
      "cloudflare-warp"
      "switchhosts"
      "orbstack"
      "obsidian"
      "claude"
      "claude-code@latest"
      # "background-music"
      # "blackhole-2ch"
      "cyberduck"
    ];
    brews = [
      "mysql-client"
      # "libpq"
      "udunits" # for R stuff
      "zeromq" # for R stuff
      "git" # for ComfyUI
      "harfbuzz" # libremap
      "djvulibre"
      "djview4"
      # "opencode"
      "tor"
    ];
  };
}
