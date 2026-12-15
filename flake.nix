{
  description = "atk-tool nix flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      version = "0.2.0";
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
      nixpkgsFor = forAllSystems (system: import nixpkgs { inherit system; });
    in
    {
      packages = forAllSystems (system: {
        default = nixpkgsFor.${system}.buildGoModule {
          pname = "atk-tool";
          inherit version;
          src = ./.;
          vendorHash = "sha256-Imyr7hUSD3Zec0SzPw7DBN65S3feCeddmhlySoeIG0Q=";
          nativeBuildInputs = [ nixpkgsFor.${system}.pkg-config ];
          buildInputs = [ nixpkgsFor.${system}.udev ];
          subPackages = [ "cmd/atk-tool" ];
          ldflags = [
            "-s"
            "-w"
            "-X main.version=v${version}"
          ];
        };
      });

      nixosModules.default =
        {
          config,
          lib,
          pkgs,
          ...
        }:
        {
          options.services.atk-tool.enable = lib.mkEnableOption "atk-tool HID configuration";

          config = lib.mkIf config.services.atk-tool.enable {
            environment.systemPackages = [ self.packages.${pkgs.stdenv.hostPlatform.system}.default ];

            services.udev.packages = [
              (pkgs.writeTextFile {
                name = "hidraw-uaccess-rule";
                destination = "/etc/udev/rules.d/70-atk-tool-hidraw-uaccess.rules";
                text = ''
                  # Ensure uaccess is applied before 73-seat-late.rules
                  SUBSYSTEM=="hidraw", ATTRS{idVendor}=="373b", TAG+="uaccess"
                '';
              })
            ];
          };
        };

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgsFor.${system};
        in
        {
          default = pkgs.mkShell {
            buildInputs = [
              pkgs.go
              pkgs.gopls
              pkgs.udev
              pkgs.delve
              pkgs.golangci-lint
            ];

            env = {
              CGO_CFLAGS = "-U_FORTIFY_SOURCE";
              CGO_CPPFLAGS = "-U_FORTIFY_SOURCE";
            };
          };
        }
      );
    };
}
