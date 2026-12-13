{
  inputs,
  flake-parts-lib,
  ...
}: {
  # mostly c/o https://github.com/timewave-computer/sopsidy/blob/7eb3699b6a638340a4381fb825b8d6614cb2f5d2/docs/default.nix
  perSystem = {
    system,
    pkgs,
    ...
  }: let
    docsFlake = flake-parts-lib.mkFlake {inherit inputs;} {
      systems = [system];
      imports = [
        "${inputs.flake-parts-website}/render/render-module.nix"
      ];
      perSystem.render = {
        officialFlakeInputs = inputs;
        inputs = {
          flake-parts = {
            title = "";
            baseUrl = "";
            intro = "";
            getModules = _: [];
            flakeRef = "github:hercules-ci/flake-parts";
          };
          latex-flake = {
            flake = inputs.latex-flake;
            # title = "";
            sourcePath = ../pdf.nix;
            baseUrl = "https://github.com/adrianmgg/latex-flake/blob/main";
            flakeRef = "github:adrianmgg/latex-flake";
            attributePath = ["flakeModule"];
            intro = builtins.readFile ./README_INTRO.md;
          };
        };
      };
    };
  in {
    packages = docsFlake.packages.${system};
  };
}
