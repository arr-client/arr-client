---
date: 2026-12-28
title: The Add form offers the address of a saved service, and says where the API key is
---

Issue #973. Adding a second or later service no longer starts from an empty address, and the API key helper names the place of the key.

## Decisions

- Under the address field the form shows one "Same server as {saved name}" button for each distinct scheme and host among the saved services, in the order the services are saved. Several services on one host give one button, named after the first. http and https on one host are two servers and give two buttons.
- Tapping it fills the address field with the scheme and host of that service and the default port of the service being added, read from its module descriptor (`defaultPort`); there is no second port table. The path, the port, the credentials and the name of the saved service are never copied. The user can still edit everything; the API key stays empty.
- Nothing is prefilled when the form opens, and tapping the button sends nothing. The connection test, with its local network question and its errors, runs only when the user taps Test connection, as before; the permission flow of #164 and #27 is unchanged.
- The buttons show only while the address field is empty or still holds exactly an address that a button fills. Once the user types something else the buttons go, so a typed address is never replaced; deleting the text brings them back.
- Saved services of the same kind as the one being added are not offered: a second Sonarr at the default port of a host that already has Sonarr would name the first one's address. A second instance on another port is typed by hand.
- A saved address with a base path (a reverse proxy at /sonarr) gives a fill without the path, because the path belongs to that service, not to the server. The line under the buttons and the spoken hint of each button say "Fills the address only. Add the path yourself if your server uses one." The filled address shows in the field at once.
- A trailing dot on a host (`nas.lan.`) is the same server as `nas.lan`, and the first one saved names the button. Surrounding spaces in the address field are ignored when deciding whether the buttons show.
- Tapping a button, like any edit of the address, drops a passed test result, so Add asks for a new test.
- The edit form and a profile with no saved service show nothing, and add no gap.
- The button is an outlined button with an icon, not a chip: the Material chip does not wrap a long service name and squeezes its label to nothing at 200 percent text and above. It wraps its text, is at least 48 dp by 48 dp with the tap target padded, and a screen reader hears the name and, as a hint, what it fills.

## Where the key is

The place is a field of the module descriptor (`apiKeyPlace`), like the default port, so the app names no service. The helper under the API key field names it only where it is known to be right:

- Sonarr, Radarr, Lidarr, Readarr, Prowlarr and Bazarr: "In {service}: Settings, General, Security, API key".
- Seerr: "In {service}: Settings, General, API key".
- Bazarr's wording comes from third-party documentation, because the official wiki could not be read (it redirects); check it on a real Bazarr server before release.
- qBittorrent and anything else keeps "Find it in the settings of {service}". The place of the qBittorrent API key (5.2 and later) was not verified, so none is named.

## Relaxed

The acceptance criterion "offers a connection test on save as today" needs no change: the form already offers the test and Save anyway as before. The note about not offering a local-network address was read as keeping the permission flow unchanged, so a local address is offered like any other and the local network question appears on Test.

Device checks: docs/release-checks/add-next-service-same-server-and-api-key-place-973-device-checklist.md.
