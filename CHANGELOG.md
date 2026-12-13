# Changelog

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
