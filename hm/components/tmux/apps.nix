{pkgs, ...}: {
  gitStatus = pkgs.writeShellApplication {
    name = "tmux-git-status";
    runtimeInputs = with pkgs; [
      git
      gawk
    ];
    text = ''
      set -euo pipefail

      cd "''${1:-.}" 2>/dev/null || exit 0
      out="$(git status --porcelain=v2 --branch 2>/dev/null)" || exit 0

      printf '%s\n' "$out" | awk '
        /^# branch.oid / { oid = substr($3, 1, 7) }
        /^# branch.head / { head = $3 }
        /^# branch.ab / { ahead = $3 != "+0"; behind = $4 != "-0" }
        /^u / { conflict = 1 }
        /^\? / { dirty = 1 }
        /^[12] / {
          if (substr($2, 1, 1) != ".") staged = 1
          if (substr($2, 2, 1) != ".") dirty = 1
        }
        END {
          if (head == "(detached)") head = oid
          if (length(head) > 20) head = substr(head, 1, 19) "…"

          color = "#a6e22e"
          if (staged) color = "#7dcfff"
          if (dirty) color = "#e0af68"
          if (conflict) color = "#f7768e"

          printf "#[fg=%s]%s", color, head
          if (ahead) printf "#[fg=#7aa2f7]↑"
          if (behind) printf "#[fg=#bb9af7]↓"
        }
      '
    '';
  };
}
