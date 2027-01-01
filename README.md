# Linux packages of evcorehq

The `apt` and `dnf` repositories of evcorehq, at
<https://evcorehq.github.io/packages>. For macOS, use
[homebrew-tap](https://github.com/evcorehq/homebrew-tap).

## Use the repository

Debian 13, Ubuntu 24.04:

```sh
sudo curl -fsSLo /etc/apt/keyrings/evcorehq.asc https://evcorehq.github.io/packages/evcorehq.asc
sudo curl -fsSLo /etc/apt/sources.list.d/evcorehq.sources https://evcorehq.github.io/packages/evcorehq.sources
sudo apt update
```

Red Hat, Rocky, Alma:

```sh
sudo curl -fsSLo /etc/yum.repos.d/evcorehq.repo https://evcorehq.github.io/packages/evcorehq.repo
```

Then install a package with `apt` or `dnf`. Later updates come with the updates
of your system.

| Package | What it is |
| --- | --- |
| `ocpp` | The [OCPP engine](https://github.com/evcorehq/ocpp): programs, settings and systemd services |
| `ocpp-server` | `ocpp` with PostgreSQL and Valkey on the same host, ready for stations. From ocpp v0.12.0 |
| `octane` | [Octane](https://github.com/evcorehq/octane): tests a CSMS against OCPP 1.6, 2.0.1 and 2.1 |

On Enterprise Linux 9, run `sudo dnf module enable postgresql:16` before you
install `ocpp-server`.

The repositories have the latest version of each package. Older ones are on the
release page of each project.

## Preview packages

These packages are in development. They come from the branch `main` of each
project, after its tests, and have no release yet. They are in a channel of their
own, which you add next to the one above.

Debian 13, Ubuntu 24.04:

```sh
sudo curl -fsSLo /etc/apt/sources.list.d/evcorehq-preview.sources https://evcorehq.github.io/packages/evcorehq-preview.sources
sudo apt update
```

Red Hat, Rocky, Alma:

```sh
sudo curl -fsSLo /etc/yum.repos.d/evcorehq-preview.repo https://evcorehq.github.io/packages/evcorehq-preview.repo
```

| Package | What it is |
| --- | --- |
| `evcore` | [EVcore](https://github.com/evcorehq/evcore): a Charging Station Management System with its OCPP engine, as systemd services. Not next to `ocpp`, which holds the same engine |
| `evcore-zitadel` | The [sign-in of EVcore](https://github.com/evcorehq/evcore-zitadel). `evcore` recommends it, so `apt` and `dnf` install both |
| `virtual-evse` | [Virtual charging stations](https://github.com/evcorehq/virtual-evse), with the command `vevse`. It needs Docker |

On Enterprise Linux 9, run `sudo dnf module enable postgresql:16` before you
install `evcore`.

To leave the channel, delete the file that you added. The next release then
replaces the preview package.

## How it works

[`versions.txt`](versions.txt) has the release that each project serves here. The
workflow [Publish](.github/workflows/publish.yml) looks for new releases once a
day. It downloads their packages, checks the cosign signature, builds both
repositories, signs them and puts them on GitHub Pages.

[`preview.txt`](preview.txt) has a commit for each project of the preview channel,
and the workflow of that project whose tests must pass first. Publish takes the
latest such commit of `main`. The workflow
[Preview packages](.github/workflows/preview.yml) builds it.

| To | Do |
| --- | --- |
| Publish the latest versions now | `gh workflow run publish.yml --repo evcorehq/packages` |
| Add a project | Add a line to `versions.txt`. Its releases need `.deb` and `.rpm` files, `checksums.txt` and `checksums.txt.sigstore.json`, made by a workflow `release.yml` |
| Add a project to the preview channel | Add a line to `preview.txt`. GoReleaser must build its packages, with `{{ .CommitTimestamp }}` in the version of a snapshot |
| Go back to an older version | Change `versions.txt` on `main`, and disable the workflow's schedule until a fixed release exists |

### Set up, once

`scripts/create-key.sh` makes the signing key and stores it in the secret
`SIGNING_KEY` of the environment `github-pages`. In the settings of the
repository, GitHub Pages must have GitHub Actions as its source.

### Test a change

```sh
scripts/fetch.sh packages/stable
mkdir -p packages/preview   # and put the .deb and .rpm files of preview packages there
scripts/build.sh packages public http://localhost:8099
scripts/test.sh public
```

`build.sh` signs with the secret key in your GnuPG home folder. Set `GNUPGHOME`
to a folder with a test key.
