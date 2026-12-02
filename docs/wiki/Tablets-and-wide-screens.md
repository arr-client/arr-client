# Tablets and wide screens

From a window width of 600 dp, the bottom bar becomes a navigation rail beside the content. The rail
is also in v0.1.0-beta.1.

On `main` (not in the beta), lists such as the library and the queue can show the details of the
chosen item beside the list. This needs 520 dp of width for the area beside the rail, which is what
a 600 dp window leaves. With larger text the app asks for more, up to 1.5 times as much (780 dp).
A narrower area shows one at a time. The chosen item and its state are kept when the width changes,
for example when you rotate or resize the window. Choosing the current destination again closes
what is open beside its list.

Back to [Home](Home).
