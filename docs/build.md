# Build on Fedora 45

Run these commands from the repository root. The [RPM spec](../gapless-enhanced.spec) lists the development dependencies.

```sh
sudo dnf install git gcc meson ninja-build vala gettext rpm-build dnf-plugins-core
sudo dnf builddep ./gapless-enhanced.spec
meson setup build --buildtype=release --wrap-mode=nodownload
meson compile -C build
meson test -C build --print-errorlogs
```

## Fedora packages

Run `./packaging/build-rpm.sh` to build binary and source RPMs from the current Git commit. Uncommitted changes are excluded. Use `rpm --eval '%{_topdir}'` to find the output directory.

To rebuild the published package from its source RPM, run the following in the directory containing the download.

```sh
rpmbuild --rebuild ./gapless-enhanced-4.6.2-15.fc45.src.rpm
```

## Windows

The [Windows edition](../platforms/windows/) has its own [build workflow](../.github/workflows/windows.yml). Linux networking restrictions and R15 lyrics changes apply only to the Linux build.
