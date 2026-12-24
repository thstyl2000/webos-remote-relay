#!/bin/sh
# Builds both apps and installs them on the TV: ./install.sh [ssh host of the TV, by default "tv"]. See README.md.
set -e
cd "$(dirname "$0")"
tv=${1:-tv}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

for app in layer redkey; do
  # npx and LG's tool keep their files in the home folder.
  HOME=$work npx --yes --package=@webos-tools/cli ares-package $app -o "$work"
done
for package in "$work"/*.ipk; do
  name=$(basename "$package")
  ssh "$tv" "cat > /media/developer/temp/$name" < "$package"
  # The TV's luna-send-pub prints nothing once its input has ended, so that stays open until the installation is over.
  for _ in $(seq 60); do
    sleep 1
    if grep -qiE '"state": *"(installed|[^"]*failed)"|"returnValue": *false' "$work/answer"; then break; fi
  done | ssh "$tv" "luna-send-pub -i luna://com.webos.appInstallService/dev/install \
    '{\"id\":\"${name%%_*}\",\"ipkUrl\":\"/media/developer/temp/$name\",\"subscribe\":true}'" > "$work/answer"
  ssh "$tv" "rm /media/developer/temp/$name"
  grep -q '"state": *"installed"' "$work/answer" || { cat "$work/answer"; exit 1; }
done
echo "Installed on $tv."
