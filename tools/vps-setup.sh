#!/usr/bin/env bash
# GravelStats VPS setup: nginx + free Let's Encrypt SSL + site pulled from GitHub.
# Run as root on the VPS:   bash vps-setup.sh            (first time)
# Later updates:            gravelstats-deploy           (pulls the latest commit from GitHub)
# Works on Ubuntu/Debian (apt) and AlmaLinux/Rocky/CentOS (dnf).
set -euo pipefail

DOMAIN="gravelstats.com"
WWW="www.gravelstats.com"
REPO="https://github.com/aiworldmeans-gif/gravelstats.com.git"
APP_DIR="/var/www/gravelstats"
WEBROOT="$APP_DIR/public"
CERT_EMAIL="${CERT_EMAIL:-hello@gravelstats.com}"

log() { echo -e "\n=== $* ==="; }

# ---------- 1. Packages ----------
if command -v apt-get >/dev/null 2>&1; then
  log "Installing nginx, git, certbot (apt)"
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -y
  apt-get install -y nginx git certbot
  NGINX_CONF="/etc/nginx/sites-available/gravelstats.conf"
  NGINX_LINK="/etc/nginx/sites-enabled/gravelstats.conf"
  rm -f /etc/nginx/sites-enabled/default
elif command -v dnf >/dev/null 2>&1; then
  log "Installing nginx, git, certbot (dnf)"
  dnf install -y epel-release || true
  dnf install -y nginx git certbot
  NGINX_CONF="/etc/nginx/conf.d/gravelstats.conf"
  NGINX_LINK=""
  # SELinux: allow nginx to read the web root
  if command -v getenforce >/dev/null 2>&1 && [ "$(getenforce)" != "Disabled" ]; then
    dnf install -y policycoreutils-python-utils || true
  fi
else
  echo "Unsupported OS: need apt or dnf." >&2; exit 1
fi
systemctl enable --now nginx

# ---------- 2. Firewall ----------
if command -v ufw >/dev/null 2>&1 && ufw status | grep -q "Status: active"; then
  log "Opening ports in ufw"; ufw allow OpenSSH; ufw allow 'Nginx Full'
elif command -v firewall-cmd >/dev/null 2>&1 && systemctl is-active --quiet firewalld; then
  log "Opening ports in firewalld"
  firewall-cmd --permanent --add-service=http --add-service=https --add-service=ssh
  firewall-cmd --reload
fi

# ---------- 3. Site from GitHub ----------
log "Getting the website from GitHub"
if [ -d "$APP_DIR/.git" ]; then
  git -C "$APP_DIR" pull --ff-only
else
  rm -rf "$APP_DIR"
  git clone --depth 1 "$REPO" "$APP_DIR"
fi
chmod -R a+rX "$APP_DIR"
if command -v semanage >/dev/null 2>&1; then
  semanage fcontext -a -t httpd_sys_content_t "$APP_DIR(/.*)?" 2>/dev/null || true
  restorecon -R "$APP_DIR" || true
fi

# Update command for later
cat > /usr/local/bin/gravelstats-deploy <<EOF
#!/usr/bin/env bash
set -e
git -C "$APP_DIR" pull --ff-only
chmod -R a+rX "$APP_DIR"
command -v restorecon >/dev/null 2>&1 && restorecon -R "$APP_DIR" || true
echo "Deployed: \$(git -C "$APP_DIR" log --oneline -1)"
EOF
chmod +x /usr/local/bin/gravelstats-deploy

# Shared site rules (used by the HTTPS server block)
SITE_RULES='
    root '"$WEBROOT"';
    index index.html;
    error_page 404 /404.html;
    location / { try_files $uri $uri/ =404; }
    location ~* \.(webp|jpe?g|png|svg|ico)$ { expires 1y; add_header Cache-Control "public"; try_files $uri =404; }
    location ~* \.(css|js)$ { expires 30d; add_header Cache-Control "public"; try_files $uri =404; }
    location ~ /\.(?!well-known) { deny all; }
    gzip on;
    gzip_types text/css application/javascript image/svg+xml application/xml text/plain application/json;
    add_header X-Content-Type-Options "nosniff" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;
    add_header X-Frame-Options "SAMEORIGIN" always;
'

# ---------- 4. HTTP-only config (needed to get the certificate) ----------
log "Writing temporary HTTP config"
cat > "$NGINX_CONF" <<EOF
server {
    listen 80;
    listen [::]:80;
    server_name $DOMAIN $WWW;
$SITE_RULES
}
EOF
[ -n "$NGINX_LINK" ] && ln -sf "$NGINX_CONF" "$NGINX_LINK"
nginx -t && systemctl reload nginx

# ---------- 5. SSL certificate ----------
log "Requesting free SSL certificate (Let's Encrypt)"
certbot certonly --webroot -w "$WEBROOT" -d "$DOMAIN" -d "$WWW" \
  --non-interactive --agree-tos -m "$CERT_EMAIL" --keep-until-expiring \
  --deploy-hook "systemctl reload nginx"
CERT_DIR="/etc/letsencrypt/live/$DOMAIN"

# ---------- 6. Final config: HTTPS, www -> apex, http -> https ----------
log "Writing final HTTPS config"
cat > "$NGINX_CONF" <<EOF
# HTTP: certificate renewals + redirect everything to https://$DOMAIN
server {
    listen 80;
    listen [::]:80;
    server_name $DOMAIN $WWW;
    location /.well-known/acme-challenge/ { root $WEBROOT; }
    location / { return 301 https://$DOMAIN\$request_uri; }
}
# https://www -> https://apex
server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name $WWW;
    ssl_certificate     $CERT_DIR/fullchain.pem;
    ssl_certificate_key $CERT_DIR/privkey.pem;
    return 301 https://$DOMAIN\$request_uri;
}
# The site
server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name $DOMAIN;
    ssl_certificate     $CERT_DIR/fullchain.pem;
    ssl_certificate_key $CERT_DIR/privkey.pem;
    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
$SITE_RULES
}
EOF
nginx -t && systemctl reload nginx

# Auto-renew (certbot ships a timer on most distros; add cron as a fallback)
if ! systemctl list-timers 2>/dev/null | grep -q certbot; then
  echo "17 3 * * * root certbot renew --quiet" > /etc/cron.d/certbot-renew
fi

log "Done. https://$DOMAIN is live. Deployed: $(git -C "$APP_DIR" log --oneline -1)"
