# PeerLend accessibility audit

This first pass covers sign-in and Loan Detail in Chrome and Flutter widget tests. The course Android TalkBack audit and 200% system text-size check remain pending.

| Screen | Check | First-pass result | Remaining work |
|---|---|---|---|
| Sign-in | Labels and action names | The browser accessibility tree exposes Email, Password, Sign in, and Create an account. | Confirm Android TalkBack focus order and touch targets. |
| Loan Detail | State conveyed in words | Overdue and payment status are shown with text. Cached and unavailable states have separate messages. | Test contrast and focus order on Android, and check loading and error announcements with TalkBack. |
| Main navigation | Large text and small layout | Flutter tests cover enlarged text on a small phone, bottom navigation, and the wide-screen navigation rail. | Run the course 200% font-size check on Android. |

The automated layout test verifies that the tested small screen has no layout exceptions. It does not measure contrast, minimum touch-target size, or spoken order.


## Optional receipt camera device check

The receipt UI has text labels for capture, remove, permission settings and
delete, semantic photo labels and a live-region status for permission outcomes.
Verify TalkBack, 200% text, and 360/900 px layout on the intended Android device.
Do not mark the real-device audit complete until it has actually been performed.
