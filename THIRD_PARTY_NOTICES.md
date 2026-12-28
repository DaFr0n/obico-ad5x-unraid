# Third-party notices

**Review date:** 28 December 2026.

This repository is not an official release of any project named here.

Since version 2.0.0 it contains no copied upstream source files. The published images
are built from these AGPL-3.0 projects, with short fragments of these files edited by
the scripts in this repository:

- [Obico Server](https://github.com/TheSpaghettiDetective/obico-server):
  `backend/lib/relay.py`
- [Moonraker-Obico](https://github.com/TheSpaghettiDetective/moonraker-obico):
  `moonraker_conn.py` and `webcam_stream.py`, now in [moonraker-obico-ad5x](https://github.com/DaFr0n/moonraker-obico-ad5x)

Earlier versions, which remain in the Git history, contained files derived from
Obico Server PR #1157 (commit `23792950dfe52326c0d129811dfc14c736a9e4c0`) and
Moonraker-Obico PR #130 (commit `a497ffdd51388e382cab48f10fda83a0a1bc4959`), both
by [ddm-j](https://github.com/ddm-j) and licensed under AGPL-3.0.

A copy of the AGPL-3.0 licence text is in `LICENSES/AGPL-3.0.txt`. The images'
labels record the exact upstream image each was built from. ZMOD, Coturn and Unraid are
not included.
