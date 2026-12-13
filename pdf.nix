{
  lib,
  flake-parts-lib,
  ...
}: let
  inherit (lib) types mkOption;
  inherit (lib.attrsets) optionalAttrs;
  inherit (lib.trivial) flip pipe;
  inherit (lib.strings) escapeShellArg escapeShellArgs;
  inherit (lib.lists) optional;
  latexEngineType = types.enum ["pdflatex" "lualatex" "xelatex"];
  # TODO probably shouldn't be unspecified...
  texliveWithPackagesFunctionType = types.functionTo (types.listOf types.unspecified);
in {
  options.perSystem = flake-parts-lib.mkPerSystemOption ({
    config,
    options,
    pkgs,
    lib,
    ...
  }: let
    cfg = config.latex;
  in {
    options.latex.engine = mkOption {
      type = latexEngineType;
      default = "pdflatex";
      description = ''
        Which program to use to compile all documents.
        One of `"pdflatex"`, `"lualatex"`, `"xelatex"`.
        The required dependencies will automatically be added, **unless** you're manually setting `coreTexlivePackages` or `texlive` in which case you'll need to do that yourself.
      '';
    };
    options.latex.texlive = mkOption {
      type = types.nullOr types.package;
      description = ''
        manually set your own texlive package. you should typically use `latex.texlivePackages` instead.
      '';
    };
    options.latex.coreTexlivePackages = mkOption {
      type = texliveWithPackagesFunctionType;
      description = ''
        Like `latex.texlivePackages`, but produces an additional package list with the things `latex-flake` needs you to have in there for its basic operation.
        (This way, you don't need to explicitly specify `scheme-basic latexmk` when overriding `latex.texlivePackages`.)
      '';
      default = ps:
        [ps.scheme-basic ps.latexmk]
        ++ optional (cfg.engine == "lualatex") ps.luatex
        ++ optional (cfg.engine == "xelatex") ps.xetex;
      defaultText = lib.options.literalMD ''
        ```nix
        ps: [ps.scheme-basic ps.latexmk]
        ```
        If `engine` is `"lualatex"` or `"xelatex"`, the list above will additionally contain `ps.luatex` or `ps.xetex` respectively.
      '';
    };
    options.latex.texlivePackages = mkOption {
      type = texliveWithPackagesFunctionType;
      default = ps: [];
      description = ''
        A function which will be passed to `pkgs.texlive.withPackages` to resolve your texlive packages used by all documents.
      '';
      example = lib.literalExpression ''
        latex.texlivePackages = ps: with ps; [xcolor];
      '';
    };
    options.latex.exportDocument = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Should the package for the document itself be exported?
      '';
    };
    options.latex.exportBuilder = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Should a `<name>-builder` package also be exposed for each document?
        (This can be used to build the document without putting the compiled pdf in the nix store. e.g. `nix run .#mydocument-build`)
      '';
    };
    options.latex.exportWatchBuilder = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Should a `<name>-watch-builder` package also be exposed for each document?
        (This is like `latex.exportBuilder`, but with a wrapper script that will watch for changes to all source files and automatically re-build the document when they're changed.)

        > [!NOTE]
        > If you also want to auto-rebuild upon e.g. editing your flake to add a new latex dependency, you can do this:
        > ```bash
        > nix run nixpkgs#watchexec -- -e nix --restart -- nix run .#myDocument-watch-builder
        > ```
      '';
    };
    options.latex.exportTexlive = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Should the resolved texlive package for each document also be exposed?

        > [!WARNING]
        > This isn't implemented yet!
      '';
    };
    options.latex.env = mkOption {
      type = types.attrsOf types.str;
      default = {};
      description = ''
        Environment variables to be set when building any document.

        Per-document variables can be set in `latex.documents.<name>.env`.
      '';
    };
    options.latex.documents = mkOption {
      description = ''Documents to create.'';
      type = types.attrsOf (types.submodule {
        options.texFile = mkOption {
          type = types.path;
          description = ''
            The main source file for this document.
          '';
        };
        options.src = mkOption {
          type = types.nullOr types.fileset;
          description = ''
            A fileset containing all the input files this document requires.
            If not specified, defaults to a fileset containing just this document's `.texFile`.

            > [!NOTE]
            > This document's `.texFile` will be implicitly included in this fileset, you don't need to add that manually.
          '';
        };
        options.root = mkOption {
          type = types.nullOr types.path;
          description = ''
            Root used to resolve the `src` fileset into a store path via `lib.fileset.toSource`.
            If not specified, defaults to the parent directory of this document's `texFile`.
          '';
        };
        options.engine = mkOption {
          type = types.nullOr latexEngineType;
          description = ''
            Per-document override of engine. See `latex.engine` for details.
          '';
        };
        options.texlive = mkOption {
          type = types.nullOr types.package;
          description = ''
            Like `latex.texlive`, but for just this document.
          '';
        };
        options.texlivePackages = mkOption {
          type = texliveWithPackagesFunctionType;
          default = ps: [];
          description = ''
            Specify additional packages for just this document, to be merged together with the global `latex.texlivePackages`.
          '';
        };
        options.extraBuildInputs = mkOption {
          type = types.listOf types.package;
          default = [];
          description = ''
            Additional packages needed to build this document, other than the latex ones.
          '';
        };
        options.exportDocument = mkOption {
          type = types.nullOr types.bool;
          description = options.latex.exportDocument.description;
        };
        options.exportBuilder = mkOption {
          type = types.nullOr types.bool;
          description = ''
            Like `latex.exportBuilder`, but for just this document.
          '';
        };
        options.exportWatchBuilder = mkOption {
          type = types.nullOr types.bool;
          description = ''
            Like `latex.exportWatchBuilder`, but for just this document.
          '';
        };
        options.exportTexlive = mkOption {
          type = types.nullOr types.bool;
          description = ''
            Like `latex.exportTexlive`, but for just this document.
          '';
        };
        options.version = mkOption {
          type = types.str;
          default = "1";
          description = ''
            Version number for the derivation that builds this document.
          '';
        };
        options.env = mkOption {
          type = types.attrsOf types.str;
          default = {};
          description = ''
            Environment variables to be set when building the document.

            This option is merged with the top-level `latex.env`, so any variables set there and not overriden here will be inherited.
          '';
        };
      });
    };

    config.packages = flip lib.attrsets.concatMapAttrs cfg.documents (name: doc: let
      texlivePackagesFn = ps:
        (cfg.coreTexlivePackages ps)
        ++ (cfg.texlivePackages ps)
        ++ (doc.texlivePackages ps);
      # TODO there's probably a more nix idiomatic way of doing this
      # TODO also this should have a more descriptive name
      getThing = name: default:
        if doc.${name} or null != null
        then doc.${name}
        else if cfg.${name} or null != null
        then cfg.${name}
        else default;
      getThing' = name:
        if doc.${name} or null != null
        then doc.${name}
        else cfg.${name};
      engine = getThing' "engine";
      texlive = getThing "texlive" (pkgs.texlive.withPackages texlivePackagesFn);
      texFile = doc.texFile;
      root = getThing "root" (dirOf texFile);
      srcWithoutMain =
        if doc.src or null != null
        then doc.src
        else texFile;
      src = lib.fileset.union srcWithoutMain texFile;
      exportDocument = getThing "exportDocument" false;
      exportBuilder = getThing "exportBuilder" false;
      exportWatchBuilder = getThing "exportWatchBuilder" false;
      pathRelativeToRoot = lib.path.removePrefix root;
      env = (cfg.env or {}) // (doc.env or {});
      builder = pkgs.writeShellApplication {
        name = "${name}-builder";
        runtimeInputs = [texlive] ++ doc.extraBuildInputs;
        runtimeEnv = env;
        text = let
          perEngineArgs = {
            "pdflatex" = ["-pdf"];
            "lualatex" = ["-pdflua"];
            "xelatex" = ["-pdfxe"];
          };
        in ''
          mkdir -p .cache/latex
          latexmk -interaction=nonstopmode ${escapeShellArgs (perEngineArgs.${engine})} -auxdir=.cache/latex ${escapeShellArg (pathRelativeToRoot texFile)}
        '';
        derivationArgs.strictDeps = true;
      };
      # TODO should explcitly pass --project-origin to watchexec
      buildWatcher = pkgs.writeShellApplication {
        name = "${name}-watch-builder";
        runtimeInputs = [pkgs.watchexec];
        # watchexec seems to work best when called a la `--watch . --filter doc.tex` so we do it that way here
        text = let
          watchArgs = pipe src [
            lib.fileset.toList
            (map pathRelativeToRoot)
            # watchexec doesn't like `./`s in the filter things
            (map (lib.strings.removePrefix "./"))
            (lib.lists.concatMap (x: ["--filter" x]))
          ];
        in ''
          watchexec --watch . ${escapeShellArgs watchArgs} -- ${lib.meta.getExe builder}
        '';
        derivationArgs.strictDeps = true;
      };
      pdf = pkgs.stdenvNoCC.mkDerivation {
        pname = name;
        inherit (doc) version;
        src = lib.fileset.toSource {
          fileset = src;
          inherit root;
        };
        nativeBuildInputs = [builder];
        # FIXME bodge for https://github.com/NixOS/nixpkgs/blob/64edd99db0e71161886690ebcf23055725db3c38/doc/languages-frameworks/texlive.section.md#lualatex-font-cache-sec-language-texlive-lualatex-font-cache
        #       should do a more proper solution
        buildPhase = ''
          env HOME=$(mktemp -d) ${escapeShellArg builder.name}
        '';
        installPhase = ''
          mkdir -p $out
          cp *.pdf $out/
        '';
        dontFixup = true;
        strictDeps = true;
      };
    in
      optionalAttrs exportDocument {
        "${name}" = pdf;
      }
      // optionalAttrs exportBuilder {
        "${name}-build" = builder;
      }
      // optionalAttrs exportWatchBuilder {
        "${name}-watch-builder" = buildWatcher;
      });
  });
}
