{
  description = "Reproducible native (non-Docker) toolchain for Audiobook Forge";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in {
      packages = forAllSystems (system:
        let
          pkgs = import nixpkgs { inherit system; };
          nativeCommon = [
            pkgs.bash pkgs.coreutils pkgs.curl pkgs.git pkgs.gnugrep pkgs.gawk
            pkgs.uv pkgs.python311 pkgs.ffmpeg-headless pkgs.espeak-ng pkgs.pandoc
            pkgs."poppler-utils" pkgs.sox pkgs.libsndfile pkgs.procps pkgs.gcc
          ];
        in {
          native = pkgs.writeShellApplication {
            name = "native";
            runtimeInputs = nativeCommon;
            # Python wheels are built against the FHS libz soname; NixOS does not
            # expose it globally, so retain this only for these native processes.
            text = ''
              export LD_LIBRARY_PATH="/run/opengl-driver/lib:${pkgs.zlib}/lib:${pkgs.stdenv.cc.cc.lib}/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
              exec "${self}/deploy/native-linux.sh" "$@"
            '';
          };
          default = self.packages.${system}.native;
        });
      devShells = forAllSystems (system:
        let pkgs = import nixpkgs { inherit system; };
        in {
          default = pkgs.mkShell {
            packages = [ pkgs.git pkgs.curl pkgs.jq pkgs.shellcheck pkgs.uv pkgs.python311 ];
          };
        });
    };
}
