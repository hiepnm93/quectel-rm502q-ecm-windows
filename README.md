# RM502Q-AE ECM Driver Patch for Windows 10

Patched `qcecm.inf` and helper scripts to make Quectel's official ECM driver bind to the **RM502Q-AE** 5G modem (USB PID `0801`) on Windows 10/11.

The stock `qcecm.inf` shipped by Quectel (in `Quectel_Windows USB Driver(Q)_ECM`) does not list `PID_0801` in either the `[QCOM.NTamd64.6.1]` or `[QCOM.NTx86.6.1]` section, so Windows fails to install a driver for `MI_04` when the modem is switched to ECM mode (`AT+QCFG="usbnet",1`). This repo adds the missing hardware ID.

## Why ECM?

On the RM502Q-AE the choices for USB net mode (`AT+QCFG="usbnet"`) are:

| Value | Mode | Windows | macOS | Linux |
|------:|------|:-:|:-:|:-:|
| 0 | NDIS / QMI | needs Quectel driver | no | `qmi_wwan` |
| 1 | **ECM** | needs **this patch** | **native** | native |
| 2 | MBIM | native `wmbclass` | needs Sonoma 14+ / `libmbim` | `cdc_mbim` |
| 3 | RNDIS | Quectel driver | no | `rndis_host` |

ECM is the only mode that "just works" on macOS (kernel binds via standard CDC class 02 subclass 06). This patch makes the same modem usable on Windows in the same ECM mode, so you can swap between OSes without re-flashing the modem.

## What was changed

A single hardware ID was added to both architecture sections of `qcecm.inf`:

```
;RM502Q-AE (patched 2026-05-20)
%Quectel_ECM_Adapter% = qecm.ndi, USB\VID_2C7C&PID_0801&MI_04
```

That's the entire diff. Nothing else in the INF or the driver binary is modified.

## Repo contents

| File | Purpose |
|------|---------|
| `qcecm.inf` | Patched INF (the only meaningful change vs. Quectel's original) |
| `qcecm.cdf` | Catalog definition file for `makecat` |
| `import_cert.cmd` | Imports your code-signing cert into LocalMachine Root + TrustedPublisher |
| `install_driver.cmd` | Runs `pnputil /add-driver /install` and `/scan-devices` |

The driver **binary** (`QuectelECMDriverV2.sys`) and the original `.cat` are **not** redistributed — get them from Quectel directly.

## How to use

### Prerequisites

1. The official **Quectel Windows USB Driver (Q) ECM** package installed (or its files available). The `.sys` binary at `ecm\X64\QuectelECMDriverV2.sys` and `ecm\x86\QuectelECMDriverV2.sys` must be next to `qcecm.inf` when you regenerate the catalog.
2. Windows SDK installed (for `makecat.exe` and `signtool.exe`), typically at `C:\Program Files (x86)\Windows Kits\10\bin\<version>\x64\`.
3. Modem at `AT+QCFG="usbnet",1` then `AT+CFUN=1,1` (the modem reboots into ECM mode).

### Steps

```cmd
:: 1. Place patched qcecm.inf next to Quectel's original ecm\ folder containing the .sys files.

:: 2. Generate a fresh catalog with correct hashes
"C:\Program Files (x86)\Windows Kits\10\bin\10.0.26100.0\x64\makecat.exe" qcecm.cdf

:: 3. Create a self-signed code-signing cert (PowerShell)
powershell -c "$c=New-SelfSignedCertificate -Subject 'CN=My Local Driver Signing' -CertStoreLocation Cert:\CurrentUser\My -KeyUsage DigitalSignature -KeyAlgorithm RSA -KeyLength 2048 -Type CodeSigningCert -TextExtension '2.5.29.37={text}1.3.6.1.5.5.7.3.3' -NotAfter (Get-Date).AddYears(5); $p=ConvertTo-SecureString 'YOUR_PASSWORD' -Force -AsPlainText; Export-PfxCertificate -Cert $c.PSPath -FilePath driversign.pfx -Password $p; Export-Certificate -Cert $c.PSPath -FilePath driversign.cer"

:: 4. Sign the catalog
"C:\Program Files (x86)\Windows Kits\10\bin\10.0.26100.0\x64\signtool.exe" sign /f driversign.pfx /p YOUR_PASSWORD /fd SHA256 /td SHA256 /tr http://timestamp.digicert.com qcecm.cat

:: 5. Trust the cert (elevated) — uses import_cert.cmd, edit the path inside first
import_cert.cmd

:: 6. Install (elevated)
install_driver.cmd
```

After `install_driver.cmd` finishes, the modem's MI_04 will bind to `qusbecm` service and a new "Quectel ECM Adapter" appears under `Get-NetAdapter` with DHCP-assigned IP from the modem's internal subnet (typically `192.168.225.0/24`).

### Verify

```powershell
Get-PnpDevice -InstanceId "USB\VID_2C7C&PID_0801&MI_04\*" | Format-List FriendlyName, Status
Get-NetAdapter | Where-Object InterfaceDescription -like "*Quectel ECM*"
Test-Connection 8.8.8.8 -Count 2
```

## Reverting

To go back to Quectel's stock state:

```powershell
# Find the published name of this patch (usually oem##.inf)
pnputil /enum-drivers | findstr /i "qcecm"

# Remove it
pnputil /delete-driver oemXX.inf /uninstall /force

# Optionally also revert the modem
# (send via AT port, e.g. /dev/cu.usbmodemXXX5 on macOS or COMx on Windows)
# AT+QCFG="usbnet",2     # back to MBIM (Windows native)
# AT+CFUN=1,1
```

## Security notes

- The repo intentionally **excludes** any `.pfx` (private key) — sign with your own self-signed cert as shown above.
- The repo intentionally **excludes** Quectel's `.sys` driver binary and other Quectel INF files — obtain them from [Quectel's support portal](https://www.quectel.com/) or your distributor.
- Self-signed driver signing requires the cert in `LocalMachine\Root` AND `LocalMachine\TrustedPublisher`. The driver binary itself remains Quectel's WHQL-signed `.sys` — only the catalog is re-signed.
- Secure Boot enabled UEFI systems may reject self-signed drivers entirely. Test signing mode (`bcdedit /set testsigning on`) is an alternative if your firmware permits it.

## Compatibility

- Tested on Windows 10 Enterprise LTSC 2021 (build 19044), x64
- Should work on Windows 11 and Server 2019/2022 since `qcecm.inf` already targets `NT 6.1+`
- Hardware: Quectel RM502Q-AE, firmware `RM502QAEAAR13A04M4G`, VID `2C7C` / PID `0801`

## License

The patch to `qcecm.inf` (the addition of one hardware ID line per architecture section) is provided as-is, no warranty. The original INF is © Quectel Wireless Solutions; the modification here is intended as a compatibility patch and does not redistribute any Quectel binary code.
