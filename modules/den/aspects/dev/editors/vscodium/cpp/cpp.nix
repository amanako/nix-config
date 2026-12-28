{den, ...}: {
  den.aspects.dev.editors.vscodium.cpp = {
    description = ''
      C and C++ for VSCodium: clangd, CMake Tools, the CodeLLDB debugger, and C-mantic Modern, which adds and moves definitions between headers and source files.
      They use the `clangd`, `cmake` and compiler on `PATH`: include `dev.editors.vscodium.cpp.toolchain`, or have the project bring them.
    '';

    includes = [
      den.aspects.dev.editors.vscodium
    ];

    hm = {pkgs, ...}: {
      programs.vscodium.profiles.default = {
        extensions = [
          pkgs.vscode-extensions.llvm-vs-code-extensions.vscode-clangd
          pkgs.vscode-extensions.ms-vscode.cmake-tools
          pkgs.vscode-extensions.vadimcn.vscode-lldb

          (pkgs.vscode-utils.buildVscodeExtension rec {
            pname = "cmantic-modern";
            version = "1.0.0";
            vscodeExtPublisher = "himanvic";
            vscodeExtName = pname;
            vscodeExtUniqueId = "${vscodeExtPublisher}.${vscodeExtName}";

            src = pkgs.fetchurl {
              url = "https://open-vsx.org/api/${vscodeExtPublisher}/${pname}/${version}/file/${vscodeExtUniqueId}-${version}.vsix";
              hash = "sha256-sv5T1Xj5VQ6zDEXsiugT0FDiou7g7ZQ+8titG9hqq9w=";
            };
          })
        ];

        userSettings = {
          # Lets clangd ask the compiler for its include paths, which on NixOS aren't in `/usr/include`.
          "clangd.arguments" = [
            "--query-driver=/nix/store/*/bin/*,/etc/profiles/per-user/*/bin/*,/run/current-system/sw/bin/*"
          ];

          # CMake Tools otherwise debugs with Microsoft's C/C++ extension, whose licence rules out VSCodium.
          "cmake.debugConfig".type = "lldb";

          # Formatted by clangd, in the project's `.clang-format` style or else LLVM's. On type, it only formats on Enter.
          "[c]" = {
            "editor.formatOnSave" = true;
            "editor.formatOnType" = true;
          };
          "[cpp]" = {
            "editor.formatOnSave" = true;
            "editor.formatOnType" = true;
          };
        };
      };
    };
  };
}
