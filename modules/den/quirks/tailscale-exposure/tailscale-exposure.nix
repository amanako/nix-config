{
  den.quirks.tailscaleExposure = {
    description = ''
      Tailscale exposure registrations for a host. Each contribution is an
      attrset (or list of attrsets) with `port`, `proto`, `mode`, `service`, and
      `aspectPath`, used by the collector to validate that no two services claim
      the same outward port on the same host.
    '';
  };
}
