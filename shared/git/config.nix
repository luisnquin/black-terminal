{
  alias = {
    undo = "reset --soft HEAD^";
    amend = "commit --amend";
  };

  core = {
    editor = "nano -w";
    whitespace = "trailing-space,space-before-tab";
  };

  url = {
    "ssh://git@github.com/" = {
      insteadOf = "https://github.com/";
    };

    "ssh://git@gitlab.com/" = {
      insteadOf = "https://gitlab.com/";
    };
  };

  init.defaultBranch = "main";
  apply.whitespace = "fix";
  branch.sort = "-committerdate";
  color.ui = "auto";
  rebase.autoStash = true;
  merge.ff = "only";
  pull.rebase = true;
  fetch = {
    prune = true;
    pruneTags = true;
  };
  help.autocorrect = "prompt";

  column.ui = "auto";
  commit.verbose = true;
  diff = {
    algorithm = "histogram";
    colorMoved = "zebra";
    ignoreSubmodules = "all";
  };
  merge.conflictStyle = "zdiff3";
  push = {
    autoSetupRemote = true;
    followTags = true;
  };
  rebase = {
    autoSquash = true;
    updateRefs = true;
  };
  rerere.enabled = true;
  tag.sort = "version:refname";
}
