{
  config,
  pkgs,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) efiArch;
  systemd = config.systemd.package;
  signed = "/var/lib/assr-systemd-boot/systemd-boot${efiArch}_%A.efi";
  dbCert = "/var/lib/sbctl/keys/db/db.pem";

  check = pkgs.writeShellApplication {
    name = "assr-systemd-boot-check";
    runtimeInputs = [ pkgs.sbsigntool ];
    text = ''
      shopt -s globstar nullglob nocaseglob
      failed=0
      for f in /boot/EFI/**/*.efi; do
        sbverify --cert ${dbCert} "$f" || failed=1
      done
      exit "$failed"
    '';
  };

  notify = pkgs.writeShellApplication {
    name = "assr-systemd-boot-notify";
    runtimeInputs = [
      systemd
      pkgs.notify-desktop
    ];
    text = ''
      failed=()
      for u in assr-systemd-boot-check.service assr-systemd-boot-update.service; do
        if systemctl is-failed --quiet "$u"; then
          failed+=("$u")
        fi
      done
      if (( ''${#failed[@]} )); then
        notify-desktop \
          -u critical \
          -i dialog-warning \
          -a assr-systemd-boot-notify.service \
          "systemd-boot problem" \
          "Failed: ''${failed[*]}. See journalctl -u <unit>."
      fi
    '';
  };
in
{
  systemd.services.assr-systemd-boot-update = {
    description = "Install the signed systemd-boot shipped with this image";
    wantedBy = [ "multi-user.target" ];
    requires = [ "boot-complete.target" ];
    after = [
      "boot-complete.target"
      "systemd-bless-boot.service"
    ];
    unitConfig.ConditionPathExists = signed;
    serviceConfig = {
      Type = "oneshot";
      BindReadOnlyPaths = "${signed}:${systemd}/lib/systemd/boot/efi/systemd-boot${efiArch}.efi";
      ExecStart = "${systemd}/bin/bootctl --graceful update";
    };
  };

  systemd.services.assr-systemd-boot-check = {
    description = "Verify EFI binaries in the ESP are signed with the db key";
    unitConfig.ConditionPathExists = dbCert;
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${check}/bin/assr-systemd-boot-check";
    };
  };

  systemd.timers.assr-systemd-boot-check = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "10m";
      OnUnitActiveSec = "1w";
      Persistent = true;
    };
  };

  systemd.user.services.assr-systemd-boot-notify = {
    description = "Notify about systemd-boot update or signature failures";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${notify}/bin/assr-systemd-boot-notify";
    };
  };

  systemd.user.timers.assr-systemd-boot-notify = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "15m";
      OnUnitActiveSec = "1w";
      Persistent = true;
    };
  };
}
