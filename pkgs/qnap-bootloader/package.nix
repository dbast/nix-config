{
  lib,
  stdenvNoCC,
  fetchzip,
  makeWrapper,
  bash,
  coreutils,
  curl,
  findutils,
  gawk,
  gnused,
  libarchive,
  openssh,
  util-linux,
}:

# QNAP TS-233/TS-433 U-Boot release bundle from
# https://github.com/dbast/qnap-ts-433-bootloader-builder
# Provides:
#   qnap-flash            - update U-Boot on the NAS eMMC (run on the NAS, as root)
#   qnap-populate-recover - install the Grml recovery payload on a "recover" partition
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "qnap-bootloader";
  # renovate: datasource=github-releases depName=dbast/qnap-ts-433-bootloader-builder
  version = "26.12.2";

  src = fetchzip {
    url = "https://github.com/dbast/qnap-ts-433-bootloader-builder/releases/download/${finalAttrs.version}/qnap-ts233-ts433-bootloader-${finalAttrs.version}.zip";
    hash = "sha256-qckddyEnxjvQ/THVBT9iFvbyr1W9x6Y0YnfGtEOWjpQ=";
    stripRoot = false;
  };

  nativeBuildInputs = [ makeWrapper ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    share=$out/share/qnap-bootloader
    mkdir -p "$share" $out/bin
    cp -r . "$share"

    # The scripts resolve assets relative to their own location (dirname "$0"),
    # so execute them in place inside the share directory.
    makeWrapper ${bash}/bin/bash $out/bin/qnap-flash \
      --add-flags "$share/flash.sh" \
      --prefix PATH : ${
        lib.makeBinPath [
          coreutils # sha256sum
          gawk
          gnused
          util-linux # dmesg
        ]
      }

    makeWrapper ${bash}/bin/bash $out/bin/qnap-populate-recover \
      --add-flags "$share/populate-recover.sh" \
      --prefix PATH : ${
        lib.makeBinPath [
          coreutils # sha256sum, mktemp
          curl
          findutils
          gnused
          libarchive # bsdtar
          openssh # ssh-keygen
          util-linux # findmnt, blkid, sync
        ]
      }

    runHook postInstall
  '';

  meta = {
    description = "U-Boot update and Grml recovery installer for QNAP TS-233/TS-433";
    homepage = "https://github.com/dbast/qnap-ts-433-bootloader-builder";
    license = with lib.licenses; [
      bsd3
      gpl2Only # U-Boot
    ];
    platforms = lib.platforms.linux;
    mainProgram = "qnap-flash";
  };
})
