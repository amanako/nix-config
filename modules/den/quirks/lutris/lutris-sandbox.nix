{
  den.quirks.lutrisSandbox = {
    description = ''
      Packages and libraries injected into Lutris' bubblewrap FHS sandbox.

      Each contribution may provide `packages` and/or `libraries`, where every
      entry is a function from the sandbox package set to a list of packages.
      The base Lutris aspect collects them into a single overridden derivation.
    '';
  };
}
