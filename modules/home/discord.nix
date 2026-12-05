{pkgs, ...}: {
  # shortcut: 1.0.171+ ignores Nix-staged modules without these keys; drop once nixpkgs has #596428
  # https://github.com/NixOS/nixpkgs/issues/587050#issuecomment-7146394872
  home.packages = [
    (pkgs.discord.override {
      unwrappedDiscord = pkgs.discord.unwrappedDiscord.overrideAttrs (old: {
        nativeBuildInputs = old.nativeBuildInputs ++ [pkgs.jq];
        postInstall =
          (old.postInstall or "")
          + ''
            for app in $out/opt/*/; do
              jq --arg root "''${app}modules" '. + { disableUpdater: true, localModulesRoot: $root }' \
                "$app/resources/build_info.json" > build_info.json
              install -m444 build_info.json "$app/resources/build_info.json"
            done
          '';
      });
    })
  ];
}
