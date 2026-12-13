# Automated partitioning in r14

## Root cause

Debian 13.8.0 ships `partman-auto` 177. Its initial display hook uses
`partman-auto/method=regular` for unattended whole-disk partitioning when
`partman-auto/disk` names a disk. With the disk unset and exactly one
eligible disk, the hook infers that disk and skips disk selection.
With multiple disks it falls through to
`partman-auto/init_automatically_partition`. r10 left that separate question
unset, so the method menu appeared on the R530. See
[`10initial_auto`](https://sources.debian.org/src/partman-auto/177/display.d/10initial_auto/).

The suggested `some_device` answer identifies the `50some_device` menu
plugin, whose regular option invokes the disk selector. This can bypass the
method question on a multi-disk system. The single-disk shortcut runs before
the method question, and the plugin requests a retry of the method menu
when the disk dialog is cancelled. A preseeded method question can select
the same plugin again on that retry. See the
[menu key handling in `partman-base`](https://sources.debian.org/src/partman-base/237/)
and the [whole-disk plugin](https://sources.debian.org/src/partman-auto/177/automatically_partition/50some_device/).

`choose_recipe` uses a fitting `expert_recipe` before consulting the stock
recipe menu. The name `boot-root` is the expert recipe's title. Setting
`partman-auto/choose_recipe` to it is unnecessary and does not make an
oversized expert recipe fit. After successful recipe application,
`autopartition` sets **Finish** as the default for the partitioning overview.
r10's independent `partman/choose_partition=finish` could skip that overview
even after a manual selection with no root filesystem. The root check then
sent partman back to the same preanswered question. See
[`recipes.sh`](https://sources.debian.org/src/partman-auto/177/lib/recipes.sh/),
[`autopartition`](https://sources.debian.org/src/partman-auto/177/autopartition/),
and [`partman-target` mount-point checks](https://sources.debian.org/src/partman-target/).

## Implementation

- The custom preseed installs a small display hook using
  `partman/early_command`. It calls Debian's `select_auto_disk` with an
  unseen disk question on each attempt and calls `autopartition` with the
  selected disk. The hook checks that the expert recipe fits before invoking
  the handler so that a small disk cannot trigger a stock recipe. Global
  priority stays at `high`.
- The hook retains only the selected disk in partman's working directory.
  That bounds recipe updates, filesystem handling and commits to that disk.
  It also keeps a pre-existing ESP on another disk out of the
  `partman-efi` fstab scan, which selects the first partition marked for EFI.
  The standard UEFI GRUB path uses the ESP mounted at
  `/target/boot/efi` and the existing NVRAM setting.
  The custom preseed opts into staying in UEFI mode if Debian detects a
  legacy BIOS layout, before the separate destructive-write confirmation.
  [`partman-efi` 110](https://sources.debian.org/src/partman-efi/110/),
  [`grub-installer` 1.212](https://sources.debian.org/src/grub-installer/1.212/grub-installer/)
- r14 leaves `partman/confirm` and `partman/confirm_nooverwrite` unset.
  The hook returns the same status as partman's **Finish** action after a
  successful recipe. Partman still runs its checks and displays the
  appropriate confirmation. Cancellation, failure or a rejected write
  returns to the main menu, where **Partition disks** starts a fresh attempt.
  [`partman-base` 237](https://sources.debian.org/src/partman-base/237/)
- r14 disables the installer scan-and-activate hooks for existing RAID and
  LVM and rejects automatic metadata removal. In particular, Debian's MD
  removal handler can erase superblocks on every member of the array it
  finds on a selected disk. The ordinary GPT commit still overwrites the
  selected disk after confirmation.
  [`partman-md` 114](https://sources.debian.org/src/partman-md/114/),
  [`partman-lvm` 156](https://sources.debian.org/src/partman-lvm/156/)

The display hook uses installer interfaces from Debian 13. Review them when
upgrading the source ISO to a new Debian release. The two customized GRUB
entries still select ext4 or XFS through `partman/default_filesystem`.
Standard entries bypass the custom preseed and hook.

## Validation

Built the VLAN-capable ISO from the signed Debian 13.8.0 netinst cache.
The builder verified the embedded preseed, OEM files, GRUB menu and VLAN
backport. The output SHA-256, preseed syntax, shell syntax and GRUB
configuration checks passed.
The original UEFI GRUB configuration matched the source ISO after removing
the two added automated entries.

The VM tests used QEMU 10.0.13 and OVMF with disposable disk images. A
test copy of the ISO routed the boot menu and installer through a serial
console. The initial runs used the r14 hook and both custom entries. A
follow-up image added the UEFI answer for legacy BIOS layouts and was used
for the legacy-layout test.

| Configuration | Result |
| --- | --- |
| Blank single SATA, ext4 | Native disk picker appeared. Confirmed the GPT ESP and ext4 root, completed installation and booted without the ISO. |
| Blank single NVMe, XFS | Native disk picker appeared. Confirmation listed only the selected NVMe ESP and XFS root. |
| Two SATA disks, ext4 | Chose the second listed disk. Declining the write returned to the installer menu and left both images blank. |
| Existing Linux GPT and ext4 data, ext4 | Selected the second SATA disk. The write confirmation listed only its replacement ESP and ext4 root. Stopped before committing. |
| Existing bootable MBR Linux layout, ext4 | Reached the disk picker without a firmware-mode prompt. Declined the write, returned to the installer menu, and retried. The second confirmation listed only the newly selected disk. |
| Two NVMe disks, ext4 | Cancelling the disk picker returned to the installer menu and left both images blank. |
| Eight mixed disks, XFS | Chose the 17 GiB SATA disk with a Windows-style GPT, beyond the first disk listed. The other disks included an NVMe data disk with its own ESP and six SCSI disks. Confirmation listed only the SATA disk. Completed installation and booted without the ISO. |
| Undersized 2 GiB SATA disk, ext4 | Debian reported the disk was too small. Acknowledging the error returned to the installer menu and the disk stayed blank. |

In both installed guests, the active Debian NVRAM entry pointed to the
PARTUUID of the selected disk's ESP and booted `EFI/debian/shimx64.efi`.
The same disk supplied `/boot/efi` and the requested root filesystem. Each
GPT had two partitions, with a roughly 1 GB ESP and the root partition
filling the remainder. The guests had no swap or separate `/boot`. Spot
checks verified OpenSSH, sudo, chrony and xfsprogs were installed and the
login banner unit was enabled.

Full-image SHA-256 checksums matched before installation and after the
eight-disk guest booted for all seven unselected disks, including the
populated NVMe disk and its ESP.

The VLAN backport's trunk question appeared, and untagged DHCP worked and
persisted through `ifupdown`. The physical R530 HBA, tagged VLAN traffic,
and Secure Boot still need coverage. Existing RAID and LVM metadata
protection was reviewed in the installer source and was not exercised on
metadata-bearing VM disks.
