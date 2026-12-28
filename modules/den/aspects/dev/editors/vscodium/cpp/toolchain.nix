{
  den.aspects.dev.editors.vscodium.cpp.toolchain = {
    description = ''
      C and C++: gcc, CMake with Ninja and Make, and clang-tools (`clangd`, `clang-format`, `clang-tidy`).
      Libraries aren't included: a project brings its own, e.g. with a dev shell.
    '';

    hm = {pkgs, ...}: {
      home.packages = with pkgs; [
        gcc
        cmake
        ninja
        gnumake
        clang-tools
      ];
    };
  };
}
