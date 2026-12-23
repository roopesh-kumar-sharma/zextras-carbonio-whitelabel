#!/usr/bin/env bash
# White-label Carbonio CE. Method: https://www.anahuac.eu/customizing-carbonio-appearance/
# Re-run after every Carbonio upgrade.
set -euo pipefail

WEB="${WEB:-/opt/zextras/web}"
BACKUP="${BACKUP:-/root/whitelabel-backups}/$(date +%F-%H%M%S)"
SHELL_UI="$WEB/iris/carbonio-shell-ui"
SVG='createElement("svg".*402-35.626"'

read -rp "Domain: " DOMAIN
[[ -n "$DOMAIN" ]] || { echo "Domain is required"; exit 1; }
read -rp "Webmail hostname [webmail.$DOMAIN]: " WEBMAIL
read -rp "Assets directory [/tmp/$DOMAIN]: " SRC
read -rp "Company name (footer): " COMPANY
read -rp "Browser tab title [$COMPANY Mail]: " TITLE
read -rp "Logo click URL [https://www.$DOMAIN]: " URL
WEBMAIL=${WEBMAIL:-webmail.$DOMAIN}
SRC=${SRC:-/tmp/$DOMAIN}
TITLE=${TITLE:-$COMPANY Mail}
URL=${URL:-https://www.$DOMAIN}
[[ "$URL" == http*://* ]] || URL="https://$URL"
# Quotes and backslashes would break brand.json
COMPANY=${COMPANY//[\\\"]/}; TITLE=${TITLE//[\\\"]/}; URL=${URL//[\\\"]/}
[[ -n "$COMPANY" ]] || { echo "Company name is required"; exit 1; }

backup() { [[ -e "$BACKUP$1" ]] || { mkdir -p "$BACKUP"; cp -a --parents "$1" "$BACKUP"; }; }
add_const() {
    grep -q 'const multidomain' "$1" ||
        sed -i '2 i const multidomain = window.location.hostname.toString();' "$1"
}

# 1. Images and hostname links
mkdir -p "$WEB/logos/$DOMAIN"
BG="$SRC/bg.jpg"; [[ -f "$BG" ]] || BG="$SRC/wallpaper.jpg"
install -m 644 "$BG" "$WEB/logos/$DOMAIN/wallpaper.jpg"
install -m 644 "$SRC/login.png" "$SRC/inside_logo.png" "$WEB/logos/$DOMAIN/"
[[ "$WEBMAIL" == "$DOMAIN" ]] || ln -sfn "$DOMAIN" "$WEB/logos/$WEBMAIL"

FAVICON=""
for e in ico png svg; do
    [[ -f "$SRC/favicon.$e" ]] || continue
    FAVICON="favicon.$e"
    install -m 644 "$SRC/$FAVICON" "$WEB/logos/$DOMAIN/$FAVICON"
    break
done

cat > "$WEB/logos/$DOMAIN/brand.json" <<EOF
{"company": "$COMPANY", "title": "$TITLE", "url": "$URL", "favicon": "$FAVICON"}
EOF
chmod 644 "$WEB/logos/$DOMAIN/brand.json"

# 2. Login page (skipped if already patched)
A=assets/8b90fe7b942c6f389f1ddd01103d3b0e.jpg
B=assets/a2ca34c391de073172d480fe7977954a.jpg
C=assets/c469e23959fd19cc40fbb5e56c083c86.png
for f in $(grep -l -e "$A" -e "$B" -e "$C" "$WEB"/login/*.js || true); do
    backup "$f"
    add_const "$f"
    sed -i "s@$A@../logos/\"+multidomain+\"/wallpaper.jpg@g
            s@$B@../logos/\"+multidomain+\"/wallpaper.jpg@g
            s@$C@../logos/\"+multidomain+\"/login.png@g" "$f"
done

# Remove stray quotes left inside the paths by an earlier manual patch
for f in $(grep -l "'\.\./logos/" "$WEB"/login/*.js || true); do
    backup "$f"
    sed -i "s@'\.\./logos/@../logos/@g; s@\(wallpaper\.jpg\|login\.png\)'@\1@g" "$f"
done

# 3. Webmail logo
for f in $(grep -rl --include='*.js' 'M306.721 72.44c-2.884-5.599' "$SHELL_UI" | xargs -r grep -l "$SVG" || true); do
    backup "$f"
    add_const "$f"
    sed -i "s@$SVG@createElement(\"img\",(({src:\"/static/logos/\" + multidomain + \"/inside_logo.png\",height:\"30\"@g" "$f"
done

# 4. Per-domain tab title, favicon, footer and logo link (our own script, not from the article)
cat > "$WEB/logos/brand.js" <<'EOF'
(async () => {
  const base = '/static/logos/' + window.location.hostname + '/';
  const res = await fetch(base + 'brand.json', { cache: 'no-cache' });
  if (!res.ok) return;
  const cfg = await res.json();
  const footer = 'Copyright \u00a9 ' + new Date().getFullYear() + ' ' + cfg.company + ', All rights reserved';

  function textNodes(el) {
    const walker = document.createTreeWalker(el, NodeFilter.SHOW_TEXT);
    const list = [];
    while (walker.nextNode()) list.push(walker.currentNode);
    return list;
  }

  function apply() {
    if (document.title !== cfg.title) document.title = cfg.title;

    if (cfg.favicon) {
      const href = base + cfg.favicon;
      let icons = document.querySelectorAll('link[rel*="icon"]');
      if (!icons.length) {
        const link = document.createElement('link');
        link.rel = 'icon';
        document.head.appendChild(link);
        icons = [link];
      }
      icons.forEach((l) => { if (l.getAttribute('href') !== href) l.setAttribute('href', href); });
    }

    document.querySelectorAll('a[href*="zextras.com"]').forEach((a) => a.setAttribute('href', cfg.url));

    for (const node of textNodes(document.body)) {
      if (!node.nodeValue.includes('\u00a9') && !node.nodeValue.includes('Copyright')) continue;
      let el = node.parentElement;
      while (el && el !== document.body && !/Copyright\s*\u00a9/.test(el.textContent)) el = el.parentElement;
      if (!el || el === document.body || el.textContent.length > 200 || el.textContent === footer) continue;
      // Edit text in place so React keeps its nodes
      textNodes(el).forEach((t, i) => { t.nodeValue = i === 0 ? footer : ''; });
    }
  }

  apply();
  new MutationObserver(apply).observe(document.documentElement,
    { subtree: true, childList: true, characterData: true });
})();
EOF
chmod 644 "$WEB/logos/brand.js"

TAG='<script src="/static/logos/brand.js" defer></script>'
while IFS= read -r f; do
    grep -qF "$TAG" "$f" && continue
    backup "$f"
    sed -i "0,/<\/head>/s@</head>@$TAG</head>@" "$f"
    grep -qF "$TAG" "$f" || echo "WARNING: no </head> in $f"
done < <(find "$WEB/login" "$SHELL_UI" -name index.html)

# Warn if a patch did not apply on this Carbonio version
grep -q '"\.\./logos/"+multidomain+"/login.png"' "$WEB"/login/*.js || echo "WARNING: login page not patched"
grep -rq 'multidomain + "/inside_logo.png' "$SHELL_UI" || echo "WARNING: webmail logo not patched"
grep -qF "$TAG" "$WEB/login/index.html" || echo "WARNING: brand.js not added to the login page"
grep -rqF --include=index.html "$TAG" "$SHELL_UI" || echo "WARNING: brand.js not added to webmail"

echo "Done: https://$WEBMAIL"
[[ ! -d "$BACKUP" ]] || echo "Restore originals with: cp -a $BACKUP/. /"
