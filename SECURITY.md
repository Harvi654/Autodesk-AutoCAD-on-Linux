# Security policy

## Reporting a problem

Please report security problems **privately**: on this repository's
**Security** tab choose **Report a vulnerability** (GitHub's private
vulnerability reporting). Only the maintainer sees the report. Please don't
open a public issue for them.

You get an answer within a few days. Once a fix is published, the report can
be made public with credit to you if you like.

## Where it belongs

AutoCAD is installed, set up and started by the shared installer of
[Autodesk-Inventor-for-Linux](https://github.com/Harvi654/Autodesk-Inventor-for-Linux)
(`get.sh`, `install.sh`, `launch.sh`, the release tags signed by the
maintainer); its [security policy](https://github.com/Harvi654/Autodesk-Inventor-for-Linux/blob/main/SECURITY.md)
covers them - report problems with them there. Here: the scripts and
research tools of this repository (`scripts/`, `tools/`,
`docs/autocad-tools/`) and its GitHub Actions workflows. The Wine it runs
on is [winum](https://github.com/Harvi654/winum); problems in Autodesk's
software or in Wine itself belong to Autodesk or to
[WineHQ](https://bugs.winehq.org/) - tell us anyway if this project makes
them worse.

## What not to send

**Never put Autodesk credentials, sign-in links, serial numbers or tokens in
a report** - not in issues, not in private reports. Some Autodesk files and
logs contain session tokens (ODIS `.info` files, Identity Manager logs) and
Process Monitor captures or registry exports can hold serial numbers and
personal data: leave them out, or share only filtered, masked output (the
tools in `docs/autocad-tools/` print names and masked paths only).

## Supported versions

The newest release of the shared installer and the `main` branch here.
