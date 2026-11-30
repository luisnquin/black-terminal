{lib}:
with lib; {
  enable = mkEnableOption "Shared git";

  user = {
    name = mkOption {
      type = types.str;
      description = "Git user.name";
    };
    email = mkOption {
      type = types.str;
      description = "Git user.email";
    };
  };

  signing = {
    format = mkOption {
      type = types.enum ["openpgp" "ssh"];
      default = "openpgp";
      description = "Whether commits are signed with GnuPG or an SSH key from the agent.";
    };
    key = mkOption {
      type = types.nullOr types.str;
      default = null;
      example = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI...";
      description = "Signing key: a GnuPG key id, or an SSH public key when format is ssh. Null lets the signer pick.";
    };
  };
}
