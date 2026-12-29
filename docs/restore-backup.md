# Restore from backup

The backup contains Paperless, the Caddy certificates and the Syncthing config.
It does **not** contain Seafile, Gitea, Jellyfin or AdGuard data.

## Before you start

You need:

- the Ansible Vault password
- this repo on your Mac

If you do not have the Vault password, you can still open the backup with the restic password from your password manager.

There are three copies of the backup:

| Copy | Where |
|---|---|
| Pi SSD | `~/ssd/syncthing/data/backup/restic` |
| Syncthing | Mac, Windows, Steam Deck |
| Google Drive | `rclone:gdrive:homelab-restic` |

What to do:

- **Only Paperless is broken:** do parts 2, 3 and 5.
- **New Pi, but the old SSD works:** do only part 1. Your data is still on the SSD.
- **New SSD:** do all parts.

Run all commands for the Mac in the folder of this repo.

## Part 1: Prepare a new SSD or a new Pi

Skip this part if only Paperless is broken.

1. New Pi only: install Raspberry Pi OS with the user `pi` and the address `192.168.0.138`. Then, on the Mac, remove the old SSH key of the Pi and copy your own key

```sh
ssh-keygen -R 192.168.0.138
ssh-copy-id pi@192.168.0.138
```

2. New SSD only: on the Pi, find the name of the SSD partition, for example `sda1`. If the SSD has no partition, use the name of the disk, for example `sda`

```sh
lsblk -o NAME,SIZE,FSTYPE,MODEL
```

3. New SSD only: on the Pi, format it. **This deletes everything on it, so check the name twice**

```sh
sudo mkfs.ext4 /dev/sda1
sudo blkid /dev/sda1
```

4. New SSD only: copy the `UUID` from the last command to `ssd_uuid` in `playbooks/hardware/ssd.yml`
5. On the Mac, install everything except the services

```sh
./run.sh --tags hardware,system,packages
```

6. New SSD only: on the Pi, make `pi` the owner of the SSD

```sh
sudo chown pi:pi ~/ssd
```

7. New SSD only: on the Mac, copy the backup to the Pi. Skip this step if the Mac copy is lost. **Do it before the next step**, or Ansible will create a new, empty backup

```sh
ssh pi@192.168.0.138 mkdir -p ssd/syncthing/data/backup
scp -r ~/Syncthing/backup/restic pi@192.168.0.138:ssd/syncthing/data/backup/
```

8. On the Mac, install the services

```sh
./run.sh --tags services
```

## Part 2: Get the files from the backup

Do this part on the Pi.

1. Stop the nightly backup, so it does not save an empty Paperless

```sh
sudo systemctl stop backup.timer
```

2. Load the backup password

```sh
cd ~/ssd/backup && set -a && . ./.env && set +a
```

3. Choose the backup on the SSD (it is also there if you copied it from the Mac in part 1)

```sh
REPO=~/ssd/syncthing/data/backup/restic
```

If you do not have it, use Google Drive instead:

```sh
REPO=rclone:gdrive:homelab-restic
```

4. Show the list of backups

```sh
restic -r "$REPO" snapshots
```

5. Restore the newest backup to a temporary folder. If you want an older one, write its ID instead of `latest`

```sh
restic -r "$REPO" restore latest --target ~/ssd/restore
```

## Part 3: Restore Paperless

1. On the Pi, check which Paperless version made the backup

```sh
grep -o '"version": *"[^"]*"' ~/ssd/restore/home/pi/ssd/paperless/export/metadata.json
```

2. On the Mac, write this version in `playbooks/services/templates/paperless/compose.yml.j2` instead of `latest`, for example:

```yaml
image: ghcr.io/paperless-ngx/paperless-ngx:3.6.1
```

3. On the Pi, stop Paperless and keep the old data in another folder

```sh
cd ~/ssd/paperless && docker compose down
cd ~/ssd && mv paperless paperless-old
```

4. On the Mac, start a new, empty Paperless

```sh
ansible-playbook -i inventory.ini playbooks/services/paperless.yml --ask-vault-pass
```

5. On the Pi, wait until `paperless` is `healthy`. This can take a few minutes

```sh
docker ps --filter name=paperless
```

6. Copy the restored files to the new Paperless

```sh
cp -r ~/ssd/restore/home/pi/ssd/paperless/export/. ~/ssd/paperless/export/
```

7. Import them

```sh
docker exec paperless document_importer ../export --no-progress-bar
```

8. Check the documents. You should see `No issues detected`

```sh
docker exec paperless document_sanity_checker --no-progress-bar
```

9. Open <https://paperless.home>, log in with your old username and password, and open a few documents
10. On the Mac, change the version back to `latest` and run the playbook again

```sh
ansible-playbook -i inventory.ini playbooks/services/paperless.yml --ask-vault-pass
```

11. If you used API tokens, create new ones in Paperless. They are not in the backup

## Part 4: Restore Caddy and Syncthing

Skip this part if only Paperless was broken. Do it on the Pi.

1. Put back the Caddy certificates, so your devices trust the `.home` pages again

```sh
docker stop caddy
sudo mv ~/ssd/caddy/data/caddy ~/ssd/caddy/caddy-old
sudo cp -r ~/ssd/restore/home/pi/ssd/caddy/data/caddy ~/ssd/caddy/data/
docker start caddy
```

2. Restart SeaDoc, because it uses the Caddy certificate

```sh
docker restart seadoc
```

3. Put back the Syncthing config, so your Mac recognises the Pi

```sh
docker stop syncthing
cd ~/ssd/restore/home/pi/ssd/syncthing/data/config
cp cert.pem key.pem config.xml ~/ssd/syncthing/data/config/
docker start syncthing
```

4. Open <https://syncthing.home> and check that the Mac is connected and the `Backup` folder is `Up to Date`

## Part 5: Finish

Do this part on the Pi.

1. Start the nightly backup again

```sh
sudo systemctl start backup.timer
```

2. Make a new backup now, and wait for the ✅ message in Discord

```sh
sudo systemctl start backup
```

3. When you are sure that everything works, delete the temporary and old files. **You cannot undo this**

```sh
sudo rm -rf ~/ssd/restore ~/ssd/paperless-old ~/ssd/caddy/caddy-old
```
