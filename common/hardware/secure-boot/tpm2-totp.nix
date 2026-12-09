{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.custom.hardware.secure-boot.tpm2-totp;
in
{
  options.custom.hardware.secure-boot.tpm2-totp = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable TPM2 TOTP support";
    };
  };

  config = lib.mkMerge [
    {
      custom.hardware.secure-boot.tpm2-totp.enable = lib.mkDefault (
        config.custom.hardware.secure-boot.enable && config.security.tpm2.enable
      );
    }
    (lib.mkIf cfg.enable {
      environment.systemPackages = [ pkgs.tpm2-totp ];

      boot.initrd.systemd = {
        services.tpm2-totp = {
          description = "Calculate and show TPM2 TOTP";
          wantedBy = [ "cryptsetup.target" ];
          before = [ "cryptsetup-pre.target" ];
          wants = [ "cryptsetup-pre.target" ];
          after = [ "tpm2.target" ];
          conflicts = [ "initrd-switch-root.target" ];
          unitConfig = {
            DefaultDependencies = "no";
            ConditionPathExists = "/dev/tpm0";
          };
          serviceConfig = {
            Type = "oneshot";
            StandardOutput = "tty";
            StandardError = "tty";
            TTYPath = "/dev/console";
          };
          script = ''
            totp=$(${pkgs.tpm2-totp}/bin/tpm2-totp calculate 2>/dev/null) || totp=""
            [[ $totp =~ ^[0-9]+$ ]] || totp="CALCULATION FAILED"

            inner=47
            printf -v rule '%*s' $((inner + 2)) ""
            rule=''${rule// /#}

            row() {
              local text=$1 left
              left=$(( (inner - ''${#text}) / 2 ))
              (( left < 0 )) && left=0
              printf '#%*s%s%*s#\n' "$left" "" "$text" $((inner - ''${#text} - left)) ""
            }

            printf '\n\n\033[1;32m'
            printf '%s\n' "$rule"
            row ""
            row "TPM2 TOTP CALCULATE"
            row ""
            row "$totp"
            row ""
            printf '%s\033[0m\n\n' "$rule"
          '';
        };
        extraBin.tpm2-totp = "${pkgs.tpm2-totp}/bin/tpm2-totp";
      };
    })
  ];
}
