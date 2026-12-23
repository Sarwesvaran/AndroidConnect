# Android Connect 1.0.1 — Transfer monitor preview

Developed by SARVS Technologies.

- Live file name, direction, per-file percentage, bytes transferred, smoothed recent throughput and estimated time remaining for USB MTP send and receive.
- Multi-file USB transfers show the current file number. Android copy/move displays read, write, readback and final verification stages; source deletion remains conditional on byte-for-byte verification.
- Detect the connected phone's negotiated USB link speed using libusb. USB 2.0 High-Speed (480 Mb/s), USB 3.x (5/10/20 Gb/s), legacy speeds and unavailable values are supported. This is the link rate rather than measured file throughput.
- Direct Wi-Fi HTTP transfers show individual progress for concurrent uploads/downloads and completed or failed status. Android download completion indicates bytes sent from the Mac, not confirmation of a saved file on the phone.
- The previous release packaging metadata fix is included. Existing logo, auto-launch, copy/cut/paste/delete, companion apps and Sparkle configuration are retained.

Quick Share/NearDrop and LocalSend companion transfers still display their own progress externally. ETA is approximate and remains unavailable until a usable speed sample is available. Physical device testing, Xcode build, production signing and installation/update testing are required before calling this a stable release.
