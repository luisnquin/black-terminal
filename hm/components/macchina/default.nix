{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.shared.macchina;
in
  with lib; {
    options.shared.macchina = {
      enable = mkEnableOption "Shared macchina";

      ascii = mkOption {
        type = types.nullOr types.lines;
        default = null;
        description = "Custom ASCII art rendered by Macchina.";
      };

      interface = mkOption {
        type = types.str;
        default = "wlan0";
        description = "Network interface for the LocalIP readout.";
      };
    };

    config = mkIf cfg.enable {
      programs.macchina = {
        enable = true;

        settings = {
          inherit (cfg) interface;
          long_uptime = true;
          long_shell = false;
          long_kernel = false;
          current_shell = false;
          physical_cores = true;
          theme = "yttrium";
        };

        themes.yttrium = {
          spacing = 1;
          padding = 0;
          hide_ascii = false;
          prefer_small_ascii = true;
          separator = "λ";
          key_color = "#583ba3";
          separator_color = "White";

          palette = {
            type = "Dark";
            visible = true;
            glyph = "[-][+] ";
          };

          bar = {
            symbol_open = "[";
            symbol_close = "]";
            hide_delimiters = true;
            visible = false;
          };

          box = {
            title = "Yttrium";
            border = "double";
            visible = false;
            inner_margin = {
              x = 2;
              y = 0;
            };
          };

          custom_ascii = mkIf (cfg.ascii != null) {
            color = "#583ba3";
            path = "${pkgs.writeText "macchina-ascii" cfg.ascii}";
          };

          randomize = {
            key_color = false;
            separator_color = false;
          };

          keys = {
            host = "Host";
            kernel = "Kernel";
            battery = "Battery";
            os = "OS";
            de = "DE";
            wm = "WM";
            distro = "Distro";
            terminal = "Terminal";
            shell = "Shell";
            packages = "Packages";
            uptime = "Uptime";
            memory = "Memory";
            machine = "Machine";
            local_ip = "Local IP";
            backlight = "Brightness";
            resolution = "Resolution";
            cpu_load = "CPU Load";
            cpu = "CPU";
          };
        };
      };
    };
  }
