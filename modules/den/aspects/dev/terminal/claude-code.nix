{
  den.aspects.dev.terminal.claude-code = {
    description = ''
      Anthropic's AI coding agent for the terminal.
      Anything else (settings, MCP servers, ...) is set through `programs.claude-code` in the user's `hm`.
    '';

    persistUser = {
      directories = [".claude"];
      files = [".claude.json"];
    };

    hm = {inputs', ...}: {
      programs.claude-code = {
        enable = true;
        package = inputs'.llm-agents.packages.claude-code;
      };
    };
  };
}
