{
  description = "Vali in Blood";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      bloodVersion = "0.0.20";
      # The platforms that Blood has a release for.
      releases = {
        x86_64-linux = { name = "linux-x86_64"; hash = "sha256-hMVuuvkEPev7NG7LHhRjv+WPla1TOITysmuJDX19kcc="; };
        aarch64-linux = { name = "linux-arm64"; hash = "sha256-CnQ6dSvJV3u4jztKc8oVkCX1OX2JN1TIaK2uwXmbKAw="; };
        aarch64-darwin = { name = "macos-arm64"; hash = "sha256-N9yIOi13pTMVJjMdo6/BDteW66rnOcXWduBWFPPNTZI="; };
      };
    in
    {
      packages = nixpkgs.lib.mapAttrs (system: release:
        let pkgs = nixpkgs.legacyPackages.${system}; in
        rec {
          default = pkgs.stdenv.mkDerivation {
            pname = "vali";
            version = "3.2.1-blood.${self.shortRev or "dirty"}";
            src = ./.;
            nativeBuildInputs = [ blood ];
            BLOOD_CC = "${pkgs.clang}/bin/clang";
            buildPhase = ''
              export HOME=$TMPDIR BLOOD_OFFLINE=1 BLOOD_PKG_CACHE=$TMPDIR/packages
              cp -r ${packages} $BLOOD_PKG_CACHE
              chmod -R u+w $BLOOD_PKG_CACHE
              blood build -o vali
            '';
            doCheck = true;
            checkPhase = "blood test";
            installPhase = "install -D vali $out/bin/vali";
            meta.mainProgram = "vali";
          };

          # What package.lock names. When it changes, set the hash to nixpkgs.lib.fakeHash and Nix
          # says what it is now.
          packages = pkgs.stdenvNoCC.mkDerivation {
            name = "vali-packages";
            src = ./.;
            nativeBuildInputs = [ blood pkgs.git pkgs.cacert ];
            buildPhase = ''
              export HOME=$TMPDIR BLOOD_PKG_CACHE=$out
              blood pkg fetch
              rm -rf $out/git $out/ffi-symbols
            '';
            dontInstall = true;
            dontFixup = true;
            outputHashMode = "recursive";
            outputHash = "sha256-VAYnbdPEQBqTdPofSSIhVWtq5kh04lIO5hU0fGzZcZs=";
          };

          # The compiler only takes a standard library that was compiled by exactly the same file, and
          # Nix has to change that file on Linux. So the library is compiled again, from its source.
          blood = pkgs.stdenv.mkDerivation {
            pname = "blood";
            version = bloodVersion;
            src = pkgs.fetchurl {
              url = "https://github.com/anomalyco/blood/releases/download/v${bloodVersion}/blood-${bloodVersion}-${release.name}.tar.gz";
              inherit (release) hash;
            };
            sourceRoot = ".";
            nativeBuildInputs = pkgs.lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.autoPatchelfHook;
            BLOOD_CC = "${pkgs.clang}/bin/clang";
            installPhase = ''
              install -D blood $out/lib/blood/blood
              mkdir $out/bin
              ln -s $out/lib/blood/blood $out/bin/blood
              if type autoPatchelf > /dev/null; then autoPatchelf $out; fi
              cp -r ${bloodSource} source
              chmod -R u+w source
              cd source
              HOME=$TMPDIR BLOOD_OFFLINE=1 BLOOD_STD_STORE=0 $out/bin/blood build --std-store $out/lib/blood/std-store
            '';
            dontFixup = true;
          };

          bloodSource = pkgs.fetchFromGitHub {
            owner = "anomalyco";
            repo = "blood";
            rev = "v${bloodVersion}";
            hash = "sha256-RkPexNHGgn8bID0+2mP7otw2nbxBY3uH7w0r8uy3XQQ=";
          };
        }) releases;
    };
}
