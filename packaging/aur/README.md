# AUR package

`PKGBUILD` builds `dynamic-island-git`: the latest commit on `main`, installed to `/usr`.

## Install it without the AUR

```sh
git clone https://github.com/Alnyz/dynamic-island
cd dynamic-island/packaging/aur
makepkg -si
```

`makepkg` runs the tests too; add `--nocheck` to skip them.

## Upload to the AUR

Once, with an AUR account and your SSH key added to it:

```sh
git clone ssh://aur@aur.archlinux.org/dynamic-island-git.git
```

Then, for the first upload and whenever this `PKGBUILD` changes:

```sh
cp PKGBUILD /path/to/dynamic-island-git/
cd /path/to/dynamic-island-git
makepkg -f && namcap PKGBUILD *.pkg.tar.zst
makepkg --printsrcinfo > .SRCINFO
git add PKGBUILD .SRCINFO
git commit -m "update"
git push
```

namcap says `plasma-pa` may not be needed. Keep it: the island loads its volume module at runtime, which namcap can't see.

New commits on `main` don't need an upload: a `-git` package builds whatever is newest when someone installs or updates it.
