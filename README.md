# SOGo Liquid Glass theme for NethServer 8

A "liquid glass" theme (dark and light) for the [SOGo](https://www.sogo.nu/) webmail of the
NethServer 8 (NS8) SOGo module: a soft slate colour field with frosted glass panels,
rounded tiles and blue accents. It covers the login page, mail (list, message view,
attachments, compose window), contacts, calendar (views, appointment dialogs and
editor) and preferences, and has small adjustments for phones.

Everything is in one file, `custom_theme.js`, which SOGo loads through its
`SOGoUIAdditionalJSFiles` setting. The original SOGo files are not modified.

*Nederlandse uitleg staat [onderaan](#nederlands).*

## Install on NethServer 8

On the NS8 node, as root:

```bash
git clone https://github.com/MadPatrick/ns8-sogo-liquid-glass.git
cd ns8-sogo-liquid-glass
DRY_RUN=1 ./install.sh        # optional: show what would change
./install.sh                  # or: ./install.sh sogo2
```

Then reload SOGo in your browser with **Ctrl+F5** (on a phone: reload the page or
clear the browser cache).

The module ID (`sogo1`, `sogo2`, ...) is optional; without it the first SOGo module
on the node is used. The container inside the module must be called `sogo-app`
(the default of the NS8 SOGo module).

### Optional: default theme

`./install.sh --default dark|light|original|auto` sets the theme for users who have
not picked one themselves (default: `light`). See [Choosing a theme](#choosing-a-theme).

### Optional: your own logo

```bash
./install.sh sogo1 --logo /root/my-logo.svg
```

The SVG replaces `img/sogo-full.svg` (the logo on the login page). It is shown on a
dark background, so use light colours.

### Update

```bash
cd ns8-sogo-liquid-glass
git pull
./install.sh
```

### Uninstall

```bash
./uninstall.sh sogo1                                   # remove the theme
./uninstall.sh sogo1 /home/sogo1/.config/state/liquid-glass-backup-YYYYMMDD-HHMMSS
                                                       # or restore an earlier state
```

## Choosing a theme

After installing, every user can pick a theme in SOGo under
**Preferences > General > Theme**:

| Option | What you get |
| --- | --- |
| Liquid Glass Light | the glass theme in light colours (default) |
| Liquid Glass Dark | the same design in dark colours |
| Original Theme | the unmodified standard SOGo theme |
| Automatic | Light or Dark, following the light/dark setting of the device |

SOGo reloads once after a change. The choice is stored **per browser**
(`localStorage` key `pdb-theme`), not per account, so phone and computer each keep
their own choice. Users who have not chosen get the server default, which is
**Liquid Glass Light** unless you install with another one:

```bash
./install.sh --default dark      # or light, original, auto
```

The login page uses the same choice.

## What the installer changes

| File (inside `/home/<module>/.config/`) | Change |
| --- | --- |
| `state/custom_theme.js` | the theme |
| `state/templates/sogo.conf.local` | adds `SOGoUIAdditionalJSFiles = (js/custom_theme.js);` |
| `systemd/user/sogo-app.service.d/liquid-glass.conf` | drop-in with `ExecStartPost=... podman cp ...` |
| `state/liquid-glass-logo.svg` | only with `--logo` |

Before changing anything it copies the existing files to
`state/liquid-glass-backup-<date>/`. Then it restarts SOGo.

### Why it survives module updates

The theme is **not** mounted with a volume, and the installer does **not** override
`ExecStart` of `sogo-app.service`. A full `ExecStart` override would keep running
the old command after an NS8 update changes it. Instead, a small drop-in adds an
`ExecStartPost` that copies the theme from the module state directory into the
freshly started container after every start. The module's own unit stays in charge,
and the state directory (with `custom_theme.js` and `sogo.conf.local`) is kept across updates.

The leading `-` in `ExecStartPost=-...` means SOGo still starts if the copy ever
fails; you would only see the standard theme.

### Module update fails with "Operation not permitted"

Older versions of the installer left the backup directories owned by root, and the
NS8 module update then stops with
`chown: changing ownership of './state/liquid-glass-backup-...': Operation not permitted`.
Run `git pull && ./install.sh` once (it repairs the existing backups too), or only fix
the ownership as root, and start the module update again:

```bash
chown -hR sogo1:sogo1 /home/sogo1/.config/state/liquid-glass-backup-*   # use your module id
```

### Already themed by hand?

If you earlier added your own `custom_theme.js`, an `override.conf` with a
`--volume .../custom_theme.js` line, or `ExecStartPost` lines, remove those first
(or restore the original `sogo-app.service.d/override.conf`). Otherwise the theme is
copied twice (harmless) or an old `ExecStart` override stays active after updates.

## Other SOGo installations (not NS8)

1. Copy `custom_theme.js` to `/usr/lib/GNUstep/SOGo/WebServerResources/js/custom_theme.js`
   (the path can differ per distribution).
2. Add to `sogo.conf`: `SOGoUIAdditionalJSFiles = (js/custom_theme.js);`
3. Restart SOGo and reload the browser with Ctrl+F5.

A SOGo package update may remove the file from step 1; copy it again afterwards.

## Notes

- Tested with SOGo 5.12 (NS8 SOGo module 2.3.x) in Chrome, and at phone width.
- The theme switches off SOGo's precompiled `css/theme-default.css` and generates the
  Angular Material theme at runtime (`generateThemesOnDemand(false)`), then adds its
  own CSS in `<style id="pdb-...">` blocks.
- HTML e-mails are shown on a white card, because many newsletters assume a white
  background.

## License

MIT, see [LICENSE](LICENSE).

---

## Nederlands

Een donker "liquid glass"-thema voor SOGo-webmail op NethServer 8: leigrijs
kleurveld, glazen panelen, afgeronde tegels en blauwe accenten, voor inlogpagina,
mail, contacten, agenda, voorkeuren en mobiel.

**Installeren** (als root op de NS8-server):

```bash
git clone https://github.com/MadPatrick/ns8-sogo-liquid-glass.git
cd ns8-sogo-liquid-glass
./install.sh            # of ./install.sh sogo2, of eerst DRY_RUN=1 ./install.sh
```

Daarna in de browser **Ctrl+F5**. Eigen logo: `./install.sh sogo1 --logo /pad/logo.svg`.
Bijwerken: `git pull && ./install.sh`. Verwijderen: `./uninstall.sh sogo1`.

**Thema kiezen:** in SOGo onder **Voorkeuren > Algemeen > Thema** kies je Liquid Glass Light
(standaard), Liquid Glass Dark, Original Theme (het gewone SOGo-thema) of Automatisch
(volgt licht/donker van je apparaat). De keuze wordt per browser bewaard
(localStorage `pdb-theme`); zonder keuze krijg je de standaard van de server: Light,
tenzij je installeert met bijvoorbeeld `./install.sh --default dark`.

Het thema blijft werken na een update van de SOGo-module, omdat het installatiescript
`ExecStart` niet overschrijft. Een kleine drop-in kopieert het thema na elke start in
de container. Heb je SOGo al eerder met de hand een eigen thema gegeven (volume of
override.conf), ruim dat dan eerst op.

**Mislukt de module-update met "Operation not permitted"** op `liquid-glass-backup-...`?
Dan zijn de back-ups van een oudere versie van het installatiescript nog van root. Voer
eenmalig `git pull && ./install.sh` uit en start de update opnieuw.
