{lib, ...}: {
  perSystem = {
    pkgs,
    self',
    ...
  }: {
    packages.generate-readme = pkgs.writeShellApplication {
      name = "generate-readme";
      runtimeInputs = [pkgs.coreutils pkgs.pandoc];
      text = ''
        cat -- ${lib.escapeShellArg "${self'.packages.generated-docs-latex-flake}/options.md"} | pandoc --from markdown --to gfm --wrap=preserve
      '';
    };
  };
}
