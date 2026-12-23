powershell:
{ config, unstable, ... }:
{
  home.packages = [ unstable.wsl2-ssh-agent ];
  systemd.user.services.wsl2-ssh-agent = {
    Unit.Description = "Windows OpenSSH agent bridge for Unix SSH";
    Service = {
      ExecStart = "${unstable.wsl2-ssh-agent}/bin/wsl2-ssh-agent --foreground --socket=${config.home.homeDirectory}/.ssh/wsl2-ssh-agent.sock --powershell-path=${powershell}";
      Restart = "on-failure";
      UMask = "0077";
    };
    Install.WantedBy = [ "default.target" ];
  };
}
