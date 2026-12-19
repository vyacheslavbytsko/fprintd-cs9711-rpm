# Chipsailing CS9711 for Fedora

Use the Chipsailing CS9711 USB fingerprint reader (`2541:0236`) with Fedora’s `fprintd`. The driver waits 500 ms before retrying after a scanner reset. Existing fingerprints stay registered when switching from a local build of this driver.

## Install on Fedora 45 x86_64

The signed [DNF repository](https://vyacheslavbytsko.github.io/fprintd-cs9711-rpm/) provides `fprintd-cs9711`. The package installs a private library for `fprintd` alongside Fedora’s `libfprint`. It also installs a targeted SELinux rule that suppresses audit messages from oneTBB’s huge-page probe while preserving the access denial.

1. If you installed a previous local build that used `90-cs9711-local.conf`, remove its service override and private library. Skip this step on a fresh installation.

   ```bash
   sudo rm -f /etc/systemd/system/fprintd.service.d/90-cs9711-local.conf \
     /usr/local/lib64/fprintd-cs9711/libfprint-2.so.2
   ```

2. Download [fprintd-cs9711.repo](https://vyacheslavbytsko.github.io/fprintd-cs9711-rpm/fprintd-cs9711.repo) and run these commands from the download directory.

   ```bash
   sudo dnf config-manager addrepo --from-repofile=./fprintd-cs9711.repo
   sudo dnf --setopt=install_weak_deps=False install fprintd-cs9711
   ```

   If prompted to import the signing key, check that its fingerprint is `F97A 6640 E242 402F C49E 8524 CFC6 7924 1783 A137`.

3. Restart `fprintd` and check your fingerprint. For a first registration, run `fprintd-enroll` before verifying.

   ```bash
   sudo systemctl restart fprintd.service
   fprintd-verify
   ```

## Licenses

The [libfprint fork](https://github.com/syshlted/libfprint-Chipsailing-CS9711) is licensed under LGPL-2.1-or-later. The [DNF repository](https://vyacheslavbytsko.github.io/fprintd-cs9711-rpm/) includes the source RPM and its packaging files.
