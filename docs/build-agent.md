Following software must be installed on the build agent:

- CMake 4.2 or later
- Visual Studio 2026 or later
- LabVIEW 2017 or later (32-bit and 64-bit)
  - Add the followng paths the `PATH` environment variable:
    - `LabVIEW_32` to the LabVIEW 32-bit installation path (e.g., `C:\Program Files (x86)\National Instruments\LabVIEW 2017`)
    - `LabVIEW_32_PORT` to the LabVIEW 32-bit port number (e.g., `3363`)
    - `LabVIEW_64` to the LabVIEW 64-bit installation path (e.g., `C:\Program Files\National Instruments\LabVIEW 2017`)
    - `LabVIEW_64_PORT` to the LabVIEW 64-bit port number (e.g., `3364`)
  - The `VIPM API` and `JKI State Machine` VI packages must be installed manually.
- LabVIEW 2017 SP1 (64-bit)
  - The VI package targets LabVIEW 2017 and must be built with this version.
  - Add the following environment variable:
    - `LabVIEW_2017_64` to the LabVIEW 2017 64-bit installation path (e.g., `C:\Program Files\National Instruments\LabVIEW 2017`)
  - Do not install the `lvssh2` VI package into this LabVIEW version. An installed copy can cross-link with the sources during the package build.
- VIPM 2026 Q1 or later (for building the VI package)
  - The `vipm` command must be available on the `PATH` of the account that runs the agent.
  - VIPM must be activated for that account and must list LabVIEW 2017 (64-bit).
- Strawberry Perl (for building OpenSSL)
- NASM (for building OpenSSL)


```ps1
winget install Kitware.CMake --source winget
winget install StrawberryPerl.StrawberryPerl --source winget
winget install NASM.NASM --source winget
```

Add NASM to the user `PATH` environment variable (`%USERPROFILE%\AppData\Local\bin\NASM`).

Move the environment variable for Strawberry Perl to the top of the system PATH environment variable (must occur before any other Perl installations, like git-scm).
