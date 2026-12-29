## A queue row says one calm sentence, the server text is on the details screen (#970): device checklist

All 3 steps below are unchecked. On a phone, with a release build of the tagged commit, a Sonarr 4 with one download that is stuck (no peers, or an import that is blocked) and one that failed, and TalkBack on for the second step.

- [ ] **Read the rows.** Open Activity. The stuck row says "Taking longer than usual" or "Needs a choice from you" and the failed row says "That copy did not download" or "Looking for another copy". No row shows a path, a hash, a client name, or the words Failed, Failing, Import blocked, Unknown state, Stalled or Error. The stuck row keeps its amber colour with a warning icon and the failed row its red colour with an error icon. Themes: [ ], [ ], [ ].
- [ ] **TalkBack.** Read each row aloud: it is the title, the percent and the sentence, in that order, as one button, and no server log line is spoken. TalkBack: [ ]. 200%: [ ]. 300%: [ ]. 320 dp: [ ].
- [ ] **Find the server text.** Tap the stuck row: the details screen shows the state in words and every reason the server gave, in full. Long-press a reason, select it and copy it; paste it somewhere to check the whole text was copied.
