{pkgs, ...}: let
  # Status line mirroring starship's "bracketed-segments" preset:
  # [dir] [branch] [git status] [model] [ctx % used/size]
  statusline = pkgs.writeShellApplication {
    name = "claude-statusline";
    runtimeInputs = with pkgs; [jq git gawk gnugrep];
    text = builtins.readFile ./statusline.sh;
  };
in {
  programs.claude-code = {
    enable = true;

    # Merge declared settings into a writable settings.json instead of
    # symlinking a read-only one, so settings changed in-app (/config,
    # /model, plugins) keep working.
    mutableSettings = true;

    settings.statusLine = {
      type = "command";
      command = "${statusline}/bin/claude-statusline";
    };
  };
}
