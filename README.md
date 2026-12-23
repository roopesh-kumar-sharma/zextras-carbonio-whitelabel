# Carbonio CE White-Label Script

`whitelable.sh` brands the Carbonio CE login page and webmail per domain.

> Unofficial. Not affiliated with or endorsed by Zextras. It edits files under `/opt/zextras/web`, so test on a non-production server or take a snapshot first.

## What it changes

| Item | Scope |
|---|---|
| Login wallpaper and logo | Per domain |
| Webmail (inside) logo | Per domain |
| Browser tab title and favicon | Per domain |
| Login footer: `Copyright © <year> <Company>, All rights reserved` | Per domain |
| Login logo click URL | Per domain |

## Requirements

- Carbonio CE, root access, Bash and GNU tools
- DNS, virtual host and certificate for the webmail hostname already configured

## Assets

Put these in `/tmp/<domain>/`:

| File | Size | Required |
|---|---|---|
| `bg.jpg` or `wallpaper.jpg` | 1920x1080 | Yes |
| `login.png` (white background) | 602x108 | Yes |
| `inside_logo.png` (transparent) | 602x108 | Yes |
| `favicon.ico`, `.png` or `.svg` | square | No |

## Usage

```bash
git clone https://github.com/<your-username>/carbonio-whitelabel.git
cd carbonio-whitelabel
sudo bash whitelable.sh
```

Run it once for each domain.

| Prompt | Default |
|---|---|
| Domain | none |
| Webmail hostname (what users type in the browser) | `webmail.<domain>` |
| Assets directory | `/tmp/<domain>` |
| Company name | none |
| Browser tab title | `<Company> Mail` |
| Logo click URL | `https://www.<domain>` |

## How it works

1. Copies assets to `/opt/zextras/web/logos/<domain>/` and links the webmail hostname to it.
2. Patches the login and webmail JavaScript so images load by hostname.
3. Writes `brand.json` for the domain and adds `brand.js` to the login and webmail `index.html`, which applies the title, favicon, footer and logo link.

## After a Carbonio upgrade

Upgrades overwrite the patched files. Run the script again for one domain; the others keep their settings if `/opt/zextras/web/logos/` survived the upgrade.

## Restore

Originals of edited JavaScript and HTML files are saved in `/root/whitelabel-backups/<timestamp>/`.

```bash
cp -a /root/whitelabel-backups/<timestamp>/. /
```

Use the backup taken before the first run. Do not restore a backup made before an upgrade onto the upgraded version.

## Troubleshooting

- `WARNING: ... not patched`: your version's asset names or code differ from the ones the script expects.
- Changes not visible: use a private window.
- Images missing: check that `https://<hostname>/static/logos/<hostname>/login.png` returns 200.

## Credits

The image and logo patching method comes from Anahuac's article [Customizing Carbonio CE appearance](https://www.anahuac.eu/customizing-carbonio-appearance/).

## Legal

Carbonio CE is licensed under the AGPL and carries Zextras trademarks and notices. Check that your changes, especially replacing the copyright footer, are permitted before using them.

The MIT license in this repository covers this script only, not Carbonio.
