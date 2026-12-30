# Gapless-Enhanced for Windows

This compatibility edition is maintained separately from the Linux player. It does not include the Linux seccomp policy or the R15 lyrics engine.

Open the [Windows build workflow](https://github.com/SurajHelloWorld/Gapless-Enhanced/actions/workflows/windows.yml), select a successful run and download the x86_64 artifact. Extract the entire bundle and keep the DLLs and data folders alongside `g4music.exe`.

The [workflow file](../../.github/workflows/windows.yml) lists the MSYS2 dependencies and packaging steps.
