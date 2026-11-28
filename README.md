**This repository contains machine-generated ebuilds that are not suitable for upstream consideration.**

# ArtCraft Gentoo overlay

This overlay packages upstream ArtCraft releases for Gentoo. Portage builds the desktop applications and their command-line tools from source. The ebuilds are keyworded `~amd64`.

| Category | Packages |
| --- | --- |
| `app-office` | `deckcraft`, `designcraft`, `gridcraft`, `wordcraft` |
| `dev-util` | `craft-anything` |
| `media-gfx` | `anicraft`, `cadcraft`, `figcraft`, `lightcraft`, `materialcraft`, `pdfcraft`, `photocraft`, `texturecraft`, `vectorcraft` |
| `media-sound` | `soundcraft` |
| `media-video` | `effectcraft`, `filmcraft` |

## Add the overlay from GitHub

Install Git and `eselect-repository`, register the overlay as `artcraft`, and sync it.

```sh
sudo emerge --ask --oneshot app-eselect/eselect-repository dev-vcs/git
sudo eselect repository add artcraft git https://github.com/kwhat/gentoo-overlay-artcraft.git
sudo emaint sync -r artcraft
```

Run `sudo emaint sync -r artcraft` again to pull overlay updates.

## Register an existing local checkout

If you manage the checkout yourself, create `/etc/portage/repos.conf/artcraft.conf` and set `location` to the absolute path of the checkout.

```ini
[artcraft]
location = /absolute/path/to/gentoo-overlay-artcraft
auto-sync = no
```

## Install a package

On an amd64 system that uses stable keywords by default, add the `~amd64` keyword for each package you want. For example, add the following line to `/etc/portage/package.accept_keywords` or to a file in that directory.

```text
app-office/wordcraft::artcraft ~amd64
```

Then install the package from the overlay.

```sh
sudo emerge --ask app-office/wordcraft::artcraft
```
