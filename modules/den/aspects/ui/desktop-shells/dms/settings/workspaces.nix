{dms, ...}: {
  dms.workspaces = {
    includes = [dms.entry];

    hm.programs.dank-material-shell.settings = {
      showWorkspaceIndex = true;
      showWorkspaceName = false;
      showWorkspacePadding = false;
      workspaceScrolling = false;
      showWorkspaceApps = true;
      workspaceDragReorder = true;
      maxWorkspaceIcons = 5;
      workspaceAppIconSizeOffset = 2;
      showOccupiedWorkspacesOnly = true;
      groupWorkspaceApps = true;
      workspaceFollowFocus = false;
      workspaceFocusedBorderEnabled = false;
      workspaceFocusedBorderColor = "primary";
      workspaceFocusedBorderThickness = 2;
    };
  };
}
