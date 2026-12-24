{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  # Omarchy-style screensaver (omarchy v3.8.4 bin/omarchy-screensaver and
  # bin/omarchy-launch-screensaver), ported from Hyprland to niri + noctalia and
  # from Python tte to ttfx.
  appId = "org.nixos.screensaver";
  # Regex for `pgrep/pkill -f`. The brackets stop the pattern from matching the
  # command line of the shell that runs it (e.g. noctalia's resume_command).
  appIdPattern = "app-id=org[.]nixos[.]screensaver";

  ttfx = inputs.ttfx.packages.${pkgs.stdenv.hostPlatform.system}.ttfx;

  # The NixOS logo, from bas3line/ascii (MIT), drawn from devicon's
  # nixos-plain.svg (MIT). The logo is a trademark of its owner.
  logo = ./screensaver/nixos.txt;

  # Runs inside each screensaver terminal: loops random ttfx effects over the
  # logo until a key is pressed or focus leaves the screensaver windows.
  screensaver = pkgs.writeShellApplication {
    name = "nixos-screensaver";
    runtimeInputs = [ttfx pkgs.jq pkgs.procps config.programs.niri.package];
    text = ''
      screensaver_in_focus() {
        niri msg -j focused-window | jq -e '.app_id == "${appId}"' >/dev/null 2>&1
      }

      exit_screensaver() {
        pkill -f '${appIdPattern}' 2>/dev/null || true
        exit 0
      }

      trap exit_screensaver SIGINT SIGTERM SIGHUP SIGQUIT

      printf '\033]11;rgb:00/00/00\007' # black background

      tty=$(tty 2>/dev/null || true)
      start=$SECONDS

      while true; do
        ttfx -i ${logo} \
          --frame-rate 120 --canvas-width 0 --canvas-height 0 --reuse-canvas \
          --anchor-canvas c --anchor-text c \
          --random-effect --no-eol --no-restore-cursor &

        while pgrep -t "''${tty#/dev/}" -x ttfx >/dev/null; do
          if read -r -n1 -t 1; then
            exit_screensaver
          fi
          # Grace period: the launcher moves focus between outputs while it
          # opens the windows.
          if ((SECONDS - start >= 2)) && ! screensaver_in_focus; then
            exit_screensaver
          fi
        done
      done
    '';
  };

  # Opens a fullscreen screensaver terminal on every output.
  #
  # Without arguments it starts the Idle screensaver and exits once the windows
  # are open. With --manual it starts the Manual screensaver: it then waits
  # until every screensaver window on every output has closed, however it
  # ended, and asks noctalia for a Lock exactly once. The launcher's own command
  # line never contains the app id, so its `pgrep` cannot match the launcher
  # itself.
  #
  # Each launcher holds a non-blocking flock for its whole life, so a launcher
  # started meanwhile (a double Mod+Ctrl+L press, or the Idle screensaver firing
  # during a Manual one) exits without doing anything. niri, not the launcher,
  # spawns the foot windows, so they never inherit the lock fd.
  launch = pkgs.writeShellApplication {
    name = "nixos-screensaver-launch";
    runtimeInputs = [
      pkgs.jq
      pkgs.procps
      pkgs.util-linux
      config.programs.niri.package
      config.programs.noctalia.package
    ];
    text = ''
      usage() {
        echo "usage: nixos-screensaver-launch [--manual]" >&2
        exit 2
      }

      manual=false
      if (($# > 1)); then
        usage
      elif (($# == 1)); then
        [[ "$1" == "--manual" ]] || usage
        manual=true
      fi

      # Another launcher is running: do nothing new.
      exec 9>"''${XDG_RUNTIME_DIR:-/tmp}/nixos-screensaver-launch-$UID.lock"
      flock -n 9 || exit 0

      running() {
        pgrep -f '${appIdPattern}' >/dev/null
      }

      count() {
        niri msg -j windows | jq '[.[] | select(.app_id == "${appId}")] | length'
      }

      # A Screensaver is already running (e.g. an Idle screensaver whose
      # launcher has exited): do nothing new, not even wait to Lock.
      running && exit 0

      focused=$(niri msg -j focused-output | jq -r '.name')

      for output in $(niri msg -j outputs | jq -r 'to_entries[] | select(.value.logical != null) | .key'); do
        before=$(count)
        niri msg action focus-monitor "$output"
        niri msg action spawn -- \
          ${lib.getExe config.programs.foot.package} \
          --app-id=${appId} \
          -o colors-dark.alpha=1.0 \
          -o colors-dark.background=000000 \
          -o main.pad=0x0 \
          -o "main.font=${config.stylix.fonts.monospace.name}:size=18" \
          -e ${lib.getExe screensaver}
        # Wait for the window to map so it lands on this output.
        for _ in $(seq 50); do
          (($(count) > before)) && break
          sleep 0.1
        done
      done

      niri msg action focus-monitor "$focused"

      if $manual; then
        while running; do
          sleep 0.5
        done
        noctalia msg session lock
      fi
    '';
  };
in {
  home.packages = [launch screensaver];

  programs.niri.settings = {
    # niri cannot hide the cursor on demand, so hide it whenever it is idle.
    cursor.hide-after-inactive-ms = 3000;

    window-rules = lib.mkAfter [
      {
        matches = [{app-id = "^org\\.nixos\\.screensaver$";}];
        open-fullscreen = true;
        geometry-corner-radius = {
          bottom-left = 0.0;
          bottom-right = 0.0;
          top-left = 0.0;
          top-right = 0.0;
        };
        background-effect.blur = false;
      }
    ];

    # Manual screensaver: a Lock follows when it ends.
    binds."Mod+Ctrl+L".action.spawn = [(lib.getExe launch) "--manual"];
  };

  # Idle screensaver: no --manual, so it ends without a Lock; the idle Lock
  # timeout stays the only idle Lock.
  programs.noctalia.settings.idle = {
    behavior_order = lib.mkBefore ["screensaver"];
    behavior.screensaver = {
      action = "command";
      enabled = true;
      timeout = 300.0;
      command = lib.getExe launch;
      resume_command = "${pkgs.procps}/bin/pkill -f '${appIdPattern}'";
    };
  };
}
