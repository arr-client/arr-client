# Dev stack

Throwaway servers for manual verification and fixture capture. The ports, the setup steps and the
limits are in the header of [`compose.yaml`](compose.yaml); `keys.sh` prints the keys and logins the
running stack made for itself.

```
docker compose -f tool/devstack/compose.yaml up -d
tool/devstack/keys.sh
docker compose -f tool/devstack/compose.yaml down -v      # stop and delete everything
```

## qBittorrent 4.4 beside the default one

The default qBittorrent is a current 5.x. Sonarr 4.0.0.748, the supported minimum, cannot sign in to
it ("Authentication Failure" when adding it as a download client), and the matrix lists qBittorrent
4.4 as the minimum. For those checks add the profile `qbittorrent-4`:

```
docker compose -f tool/devstack/compose.yaml --profile qbittorrent-4 up -d
```

- It runs `lscr.io/linuxserver/qbittorrent:4.4.5-r3-ls230` (qBittorrent 4.4.5) as the service
  `qbittorrent-4`, next to the default one, which stays as it is. Without the profile it does not
  start.
- Its web UI is on `127.0.0.1:8082` (`QBITTORRENT_4_PORT` changes it; keep the variable set for
  later compose and `keys.sh` commands). Inside the stack: `http://qbittorrent-4:8082`.
- User `admin`, password `adminadmin`: the default of this version, not a secret. Change it in the
  web UI if the port is reachable by others. 4.4 has no API keys; use the user name and password.
- It has its own config volume and shares the `media` volume, so `/data/downloads` is the same
  folder in both. Add `--profile qbittorrent-4` to `down` too, or its container and volume stay.
- Sonarr 4.0.0.748 and 4.0.20 accept it as a download client (host `qbittorrent-4`, the port above).
