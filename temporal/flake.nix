{
  description = "Temporal course development tools";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs = { nixpkgs, ... }:
    let
      systems = [ "aarch64-darwin" "x86_64-darwin" "aarch64-linux" "x86_64-linux" ];
    in
    {
      devShells = nixpkgs.lib.genAttrs systems (system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        {
          default = pkgs.mkShell {
            packages = [
              pkgs.go
              pkgs.python3
              pkgs.uv
              pkgs.jdk25
              (pkgs.maven.override { jdk_headless = pkgs.jdk25; })
            ];

            JAVA_HOME = "${pkgs.jdk25}";
          };
        });
    };
}
