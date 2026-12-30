{ lib, pkgs, ... }:
let
  inherit (import ./runtime.nix { inherit pkgs lib; }) client launcher;
  schemes = [
    "com.googleusercontent.apps.681834923750-3p9205dgnfbq0s196910u38tmn61ehc2"
    "com.readdle.spark.auth-bridge.desktop-dist"
    "oauth.redirect.com.readdle.smartmail"
  ];
  openLink = pkgs.writeShellScript "spark-mail-open-link" ''
    [[ $# == 1 ]] || exit 2
    case "$1" in
      ${lib.concatMapStringsSep "|" (scheme: "${scheme}:*") schemes})
        exec ${launcher}/bin/spark-mail --win-open-url "$1" ;;
      *) exit 2 ;;
    esac
  '';
in
{
  home.packages = [ launcher ];
  xdg.desktopEntries = {
    spark-mail = {
      name = "Spark Mail";
      genericName = "Email Client";
      settings.Keywords = "Spark;Readdle;Email;メール;";
      exec = "${launcher}/bin/spark-mail";
      icon = "${client}/spark.png";
      categories = [ "Network" "Email" ];
      settings.StartupWMClass = "spark desktop.exe";
    };
    spark-mail-wine-auth = {
      name = "Spark Mail (Wine)";
      noDisplay = true;
      exec = "${openLink} %u";
      mimeType = map (scheme: "x-scheme-handler/${scheme}") schemes;
    };
  };

  # Plasma 6.8 stores the rule order in General/Order, not General/rules.
  programs.plasma.configFile.kwinrulesrc = {
    spark-mail-frame = {
      Description = "Spark Mail (Wine): show KDE title bar";
      decorationpolicy = "server";
      decorationpolicyrule = 2;
      noborder = false;
      types = 1;
      wmclass = "spark desktop.exe";
      wmclassmatch = 1;
    };
  };
  # Append without replacing unrelated rules created in System Settings.
  programs.plasma.startup.desktopScript.spark-mail-frame = {
    runAlways = true;
    preCommands = ''
      order=$(${pkgs.kdePackages.kconfig}/bin/kreadconfig6 --file kwinrulesrc --group General --key Order)
      case ",$order," in
        *,spark-mail-frame,*) ;;
        *) ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file kwinrulesrc --group General --key Order \
             "''${order:+$order,}spark-mail-frame"
           ${pkgs.systemd}/bin/busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure ;;
      esac
    '';
    text = "";
  };
}
