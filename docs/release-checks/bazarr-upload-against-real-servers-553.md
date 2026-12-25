## Bazarr upload against real servers (#553)

Date: 2026-12-10, two throwaway containers (`lscr.io/linuxserver/bazarr:v1.6.2-ls374` and `docker.io/linuxserver/bazarr:1.5.0`), each with one episode and
one film in its database, a 3-second black video for each, a profile of English and French, and English, French and Dutch turned on. No Sonarr, no Radarr, no
provider, no phone and no screen: the requests were made with `curl` in the shape the app sends (multipart form, `forced` and `hi` in lower case), so this
checks what Bazarr does with them, not the app. The adapters and the screens are tested against fixtures recorded here. Containers, volumes and the
scratch files were removed afterwards.

| Check | 1.6.2 | 1.5.0 |
|---|---|---|
| Upload `.srt`, language `nl`, no flags (episode and film) | `204` in 8 to 82 ms, job `Uploading ...` completed in about a second, file `name.nl.srt` | `204` in 83 to 101 ms, file `name.nl.srt` |
| Upload for `en`, which has a file | `204`, the file `name.en.srt` took the new text (replaced) | the same |
| `fr` with forced and hearing impaired | `204`, file `name.fr.forced.srt` (forced wins) | the same |
| `.exe` | `500` `{"message": "Internal Server Error"}` | the same |
| `.srt` of random bytes | `204`, saved as `name.en.hi.srt` with the bytes | `204`, **nothing saved** |
| Language `zz` and an empty language | `204`, then the job **failed** (`None is not a valid language`) | `500` `{"message": "Internal Server Error"}` |
| `UPPER.SRT` | `204`, saved | `204`, saved |
| `forced=True` (capital) | `204`, read as false | `204`, read as false |
| Unknown episode, unknown film | `404` `"Episode not found"`, `"Movie not found"` | the same |
| Video moved away | `500` `"Episode file not found. Path mapping issue?"` | the same |
| Folder made read-only, a new language | `204`, nothing saved, **no `409`** | `204`, nothing saved, **no `409`** |

A first run on 1.6.2 failed every job after saving the file because the profile written for the round lacked a field Bazarr reads; that was the throwaway's
profile, not Bazarr, and the round was run again with a complete profile. Not run: a real provider, a real Sonarr or Radarr, a `409`, `forced` and `hi` set
to anything but the two words, files above 10 MB, a file name with non-ASCII letters, and any version but these two.

Recordings (sanitised with `tool/sanitize_fixture.dart`, the texts added to the closed list of `tool/fixture_allow_list.dart`): `system_languages` on both
versions, `upload_no_video` on both, `upload_server_error` on 1.5.0.
