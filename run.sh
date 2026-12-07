#!/bin/bash
# Quick install of Odoo 18 with Docker.
# Usage: run.sh <folder> [odoo_port=8018] [live_chat_port=8118] [pgadmin_port=5018]
# Secrets: ODOO_MASTER_PASSWORD, POSTGRES_PASSWORD, PGADMIN_EMAIL, PGADMIN_PASSWORD
# may be given as environment variables; otherwise the master password is asked
# for (empty = random) and the others are generated. They are written to <folder>/.env.
set -e
DESTINATION=$1
PORT=${2:-8018}
CHAT=${3:-8118}
PGADMIN=${4:-5018}
if [ -z "$DESTINATION" ]; then
    echo "Usage: $0 <folder> [odoo_port] [live_chat_port] [pgadmin_port]" >&2
    exit 1
fi

# clone Odoo directory
git clone --depth=1 https://github.com/BDO-Maroc/Hello-odoo18.git "$DESTINATION"
rm -rf "$DESTINATION/.git"

# set permission
mkdir -p "$DESTINATION/postgresql" "$DESTINATION/pgadmin-data"
sudo chmod -R 777 "$DESTINATION"

# config
if grep -qF "fs.inotify.max_user_watches" /etc/sysctl.conf; then echo $(grep -F "fs.inotify.max_user_watches" /etc/sysctl.conf); else echo "fs.inotify.max_user_watches = 524288" | sudo tee -a /etc/sysctl.conf; fi
sudo sysctl -p

# host-side ports only (inside the container Odoo keeps 8018 / 8118)
sed -i "s/\"8018:8018\"/\"$PORT:8018\"/; s/\"8118:8118\"/\"$CHAT:8118\"/; s/\"5018:80\"/\"$PGADMIN:80\"/" "$DESTINATION/docker-compose.yml"

# secrets -> .env (never committed)
gen() { tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 24; }
MASTER=${ODOO_MASTER_PASSWORD:-}
if [ -z "$MASTER" ] && [ -r /dev/tty ]; then
    read -r -s -p "Odoo master password (empty = random): " MASTER < /dev/tty || true
    echo
fi
[ -z "$MASTER" ] && MASTER=$(gen)
PG_PASS=${POSTGRES_PASSWORD:-$(gen)}
PGA_MAIL=${PGADMIN_EMAIL:-admin@example.com}
PGA_PASS=${PGADMIN_PASSWORD:-$(gen)}
(
    umask 077
    {
        printf "ODOO_MASTER_PASSWORD='%s'\n" "$MASTER"
        printf "POSTGRES_PASSWORD='%s'\n" "$PG_PASS"
        printf "PGADMIN_EMAIL='%s'\n" "$PGA_MAIL"
        printf "PGADMIN_PASSWORD='%s'\n" "$PGA_PASS"
    } > "$DESTINATION/.env"
)

# run Odoo
if docker compose version >/dev/null 2>&1; then DC="docker compose"; else DC="docker-compose"; fi
cd "$DESTINATION" && $DC up -d

echo "Started Odoo 18 @ http://localhost:$PORT | Live chat port: $CHAT | pgAdmin: http://localhost:$PGADMIN"
echo "Master password and other secrets: $DESTINATION/.env"
