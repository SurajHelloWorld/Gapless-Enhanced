# Fedora 45 packages

## R15 stable

[Installable x86_64 RPM](gapless-enhanced-4.6.2-15.fc45.x86_64.rpm) · [Source RPM](gapless-enhanced-4.6.2-15.fc45.src.rpm) · [Checksums](SHA256SUMS)

Quit the running player with Ctrl+Q. Download the binary and SHA256SUMS into the same directory. Verify the digest and install the unsigned RPM with DNF.

```sh
sha256sum --ignore-missing -c SHA256SUMS
sudo dnf install ./gapless-enhanced-4.6.2-15.fc45.x86_64.rpm
```

Check About for 4.6.2-r15 after restarting. The package shares settings with previous releases.

## Previous stable R14

[Binary RPM](gapless-enhanced-4.6.2-14.fc45.x86_64.rpm) · [Source RPM](gapless-enhanced-4.6.2-14.fc45.src.rpm)

To return to R14, quit the player and run `sudo dnf downgrade ./gapless-enhanced-4.6.2-14.fc45.x86_64.rpm` from the directory containing the R14 binary. Older packages remain here for reference.
