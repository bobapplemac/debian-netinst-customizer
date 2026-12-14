# Changelog

## r16 (2026-12-13)

- Ask about the swap file before OEM setup runs APT and updates the
  initramfs and GRUB. Create the file after setup and recheck the
  available space before writing it.

## r15 (2026-12-12)

- Offer an optional swap file through native Debian Installer dialogs on
  both automated UEFI boot entries. The installer suggests an editable
  size based on detected RAM and available space. The file is activated on
  first boot.

## r14 (2026-12-12)

- Open Debian's native disk selector from both automated boot entries,
  including on single-disk machines, then apply the existing `boot-root`
  recipe and request destructive-write confirmation.
- Return to the installer menu when disk selection is cancelled, guided
  partitioning fails, or the write is declined.
- Limit partman's recipe and commit processing to the selected disk and
  prevent automatic assembly or removal of existing RAID and LVM in the
  customized path.

See the [source analysis and validation](docs/partitioning-r14.md).

## r13 (2026-11-09)

- Added opt-in VLAN support for Debian 13 builds with a Trixie backport of
  Debian Installer `netcfg` 1.206. The customized installer offers an
  802.1Q VLAN prompt, defaults to untagged DHCP, and saves the selected
  VLAN interface through `ifupdown`. [332c207](https://github.com/bobapplemac/debian-netinst-customizer/commit/332c207)
- Added rootless `sbuild` and Docker backport build paths, verified artifact
  caching, and ISO package-index updates for the replacement installer
  component. [VLAN design and validation](docs/vlan-design.md)
- Removed the manual `chmod` step from Quick Start after the build script
  was made executable in Git. [b49eaaf](https://github.com/bobapplemac/debian-netinst-customizer/commit/b49eaaf)
- Included `sudo` in automated installs. [8446f8d](https://github.com/bobapplemac/debian-netinst-customizer/commit/8446f8d)

### Build fix before r14 (2026-12-12)

- Moved the pinned `netcfg` source download to Debian Snapshot so the
  backport can still be built after the live Debian mirror drops that
  version. Failed downloads now report the URL and remove the partial
  file. [e596408](https://github.com/bobapplemac/debian-netinst-customizer/commit/e596408)

## r11 (2026-08-24)

- Made the output filename tag configurable through `OUTPUT_TAG`, with
  `custom` as the default. [ffc33c5](https://github.com/bobapplemac/debian-netinst-customizer/commit/ffc33c5)
- Added the first checked-in automated preseed and OEM files, including
  the UEFI GPT layout with an EFI System Partition and ext4 or XFS root,
  deb822 APT sources, and a systemd service to update the login banner.
  [ffc33c5](https://github.com/bobapplemac/debian-netinst-customizer/commit/ffc33c5)
- Added a Quick Start and documented how to customize and name the build.
  [20abb14](https://github.com/bobapplemac/debian-netinst-customizer/commit/20abb14)
- Recorded the build script as executable on 2026-11-02.
  [f50069b](https://github.com/bobapplemac/debian-netinst-customizer/commit/f50069b)

## r10 (2026-08-24)

- Checked in the first available revision of the Debian 13 amd64 ISO
  builder. It discovered and cached official netinst images, checked
  their SHA-256 sums, supported offline builds and optional Debian
  signature verification, and verified the remastered output.
  [26ee8bc](https://github.com/bobapplemac/debian-netinst-customizer/commit/26ee8bc)
- The builder injected local preseed and OEM files, added ext4 and XFS
  entries to the UEFI GRUB menu, preserved Debian's standard entries,
  and generated an output checksum.
  [26ee8bc](https://github.com/bobapplemac/debian-netinst-customizer/commit/26ee8bc)
- Added the initial README and 0BSD license, and ignored cached ISOs,
  intermediate files, and generated output in Git.
  [README](https://github.com/bobapplemac/debian-netinst-customizer/commit/65395d2) ·
  [License](https://github.com/bobapplemac/debian-netinst-customizer/commit/ec261de) ·
  [Ignore rules](https://github.com/bobapplemac/debian-netinst-customizer/commit/247814f)

The entries before r14 use the build script's revision headers and Git
commit dates. The preseed and OEM files had their own counters during that
period. The first recorded builder revision is r10, and the next revision
header after r11 is r13. The available history has no snapshots for r1
through r9 or r12.
