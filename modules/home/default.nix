{
  lib,
  pkgs,
  username,
  isDarwin ? false,
  isWsl ? false,
  ...
}: let
  isLinux = !isDarwin;

  common = [
    ./claude
    ./cli.nix
    ./fish.nix
    ./starship.nix
    ./git.nix
    ./direnv.nix
    ./helix.nix
    ./yazi.nix
  ];

  linuxOnly = [
    ./foot.nix
  ];

  darwinOnly = [
    ./alacritty.nix
  ];

  # non-WSL
  nativeLinuxOnly = [
    ./gaming.nix
    ./gtk.nix
    ./niri.nix
    ./noctalia.nix
    ./screensaver.nix
    ./media.nix
    ./moonshine.nix
    ./discord.nix
    ./zed.nix
  ];

  nativeLinuxAndDarwin = [
    ./apps.nix
  ];
in {
  imports =
    common
    ++ lib.optionals isLinux linuxOnly
    ++ lib.optionals isDarwin darwinOnly
    ++ lib.optionals (!isWsl && isLinux) nativeLinuxOnly
    ++ lib.optionals (!isWsl || isDarwin) nativeLinuxAndDarwin;

  home.username = username;
  home.homeDirectory =
    if isDarwin
    then "/Users/${username}"
    else "/home/${username}";

  home.stateVersion = "26.11";
  programs.home-manager.enable = true;

  home.pointerCursor.enable = lib.mkIf (isLinux && !isWsl) true;

  # USB Automount
  services.udiskie = {
    enable = isLinux && !isWsl;
    settings = {
      # workaround for
      # https://github.com/nix-community/home-manager/issues/632
      program_options = {
        # replace with your favorite file manager
        file_manager = "${pkgs.foot}/bin/foot ${pkgs.yazi}/bin/yazi";
      };
    };
  };
}
