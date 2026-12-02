# Music and books

Add Lidarr for music, and Readarr (or Bookshelf, added as Readarr) for books, as in
[Getting started](Getting-started). Readarr is retired by its authors; see
[supported versions](https://github.com/arr-client/arr-client/blob/main/docs/user/supported-versions.md).
Neither is in v0.1.0-beta.1.

- **Library** gets **Music** (artists and albums) and **Books** (authors and books) tabs.
- Search finds artists, albums and authors to add, as in
  [Finding and adding titles](Finding-and-adding-titles). Adding an artist or author the service
  already has applies only the search choice; it keeps its own settings. For a new artist, the search
  starts after the artist has been scanned.
- The queue, history, blocklist, wanted lists, calendar and notifications work as for movies and
  series.
- **Manual import** works for music and books (see [The queue and downloads](Queue-and-downloads)).
  Lidarr deletes the file each chosen track already has, with its lyrics and other extra files.
  Readarr deletes every file the chosen book already has, of any format or edition, with their extra
  files, and in a Calibre library removes the book's formats from Calibre. Both delete for good
  unless the server has a recycle bin, and may remove the whole download, files you did not choose
  included. Files matched to different releases of one album, or editions of one book,
  cannot be imported together.

Back to [Home](Home).
