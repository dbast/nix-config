{ inputs }:
{
  name = "qnas-integration-test";

  # Keep the nixpkgs configuration from the imported host modules.
  node.pkgsReadOnly = false;

  node.specialArgs = { inherit inputs; };

  nodes.machine =
    { lib, ... }:
    {
      imports = [
        ./../machines/qnas.nix
        inputs.disko.nixosModules.disko
        inputs.home-manager.nixosModules.home-manager
        ../machines/hardware/ts-433
        inputs.nixos-monitoring-lite.nixosModules.canary
        inputs.sops-nix.nixosModules.sops
      ];

      disko.devices.disk.main.device = "/dev/vda";
      networking.interfaces.eth0.useDHCP = true;

      sops = {
        defaultSopsFile = lib.mkForce ./../secrets/ci.yaml;
        useSystemdActivation = true;
      };

      systemd.services.sops-install-secrets = {
        wantedBy = lib.mkForce [ ];
        requiredBy = lib.mkForce [ ];
      };
      systemd.timers.monitoring-lite-canary.wantedBy = lib.mkForce [ ];

      # No eMMC or QNAP device-tree model in the test VM: qnap-flash
      # --verify-only would always fail the canary. Stub the context.
      services.monitoringLite.canary.extraContext.u-boot-verify = lib.mkForce {
        script = "echo u-boot-verify-stubbed-in-test";
      };

      virtualisation.memorySize = 2048;
      virtualisation.diskSize = 8192;
    };

  testScript = ''
    import os

    machine.wait_for_unit("multi-user.target")
    machine.succeed("uname -a")
    machine.succeed("id qop")
    machine.wait_for_unit("sshd.service")
    machine.succeed("systemctl status sshd")
    machine.succeed("ip addr show")
    machine.succeed("which zsh")
    machine.succeed("which git")
    machine.succeed("which htop")
    machine.succeed("su - qop -c 'echo \$SHELL'")
    machine.succeed("mount | grep -E '(ext4)'")
    machine.succeed("df -h /")

    ci_key = os.environ.get("SOPS_AGE_KEY_FILE")
    if ci_key:
        machine.copy_from_host(ci_key, "/var/lib/sops-nix/key.txt")
        machine.succeed("chmod 600 /var/lib/sops-nix/key.txt")
        machine.succeed("systemctl start sops-install-secrets.service")
        machine.succeed("test -s /run/secrets/healthchecks-canary-url")
        machine.wait_until_succeeds("journalctl -u tor.service | grep -q 'Bootstrapped 100%'")
        machine.succeed("systemctl start monitoring-lite-canary.service")
        machine.succeed("journalctl -u monitoring-lite-canary --no-pager")
    elif os.environ.get("REQUIRE_SOPS_E2E"):
        raise RuntimeError("SOPS_AGE_KEY_FILE is required for the canary E2E test")
  '';
}
