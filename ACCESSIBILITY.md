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

## Merged-candidate automated audit (30 December)

[Main CI run 52826978676](https://github.com/123nol/peer_lend/actions/runs/52826978676) at `360466412cccb61cad4e5b77c9807f5e972e6533` passed all 119 Flutter unit/widget tests. The [Week 14 audit](test/accessibility/week14_audit_test.dart) exercises offers and the repayment form at a 320 × 844 logical-pixel test viewport. Both routes passed Flutter's Android/iOS touch-target, label and contrast guidelines; the test also browsed offers and saved a repayment with a 2.0 text scaler. The [navigation suite](test/navigation/app_navigation_test.dart) passed a 320px test at 1.4 text scale and a 1280px navigation-rail test. These are fixture-based Flutter checks, not device results. A 2.0 widget text scaler does not establish Android's system 200% setting or TalkBack reading order.

| Remaining device audit | Evidence |
|---|---|
| TalkBack focus/order, notifications and camera controls | Pending physical-device observation |
| 200% Android system text and actual 360/900px layouts | Pending physical-device observation |
| Launcher icon, splash, version, contrast across the production build | Pending installed signed-build observation |

## Post-submission host route audit — 31 December 2026 (EAT)

The follow-up expands automated layout and semantics checks to the real app router at 360 × 844 and 900 × 844 logical pixels, DPR 1, and 1.0 / 2.0 text scale. The [route audit](test/accessibility/final_route_audit_test.dart) exercises normal demo fixtures for Home, Offers, Create Offer, Offer Detail, Edit Offer (as owner), Explanation, Requests, Loan Detail, Record Repayment, Settings, Sign in, Register and Recovery. It checks layout exceptions and labeled tap targets at initial, middle and bottom scroll positions; it also runs Flutter's contrast guideline at normal text scale.

Baseline test failed at Settings at 360 px / 2.0 scale: the `DropdownButtonFormField<DemoMode>` overflowed horizontally by 11 pixels. Set the dropdown to expand within available width and allow variable-height menu items. The expanded eight-test route audit passed after the change. Earlier Week 14 320 px fixture checks remain separate. This covers the tested route states on the host; it is not a real Android 200% system setting, every possible dynamic state, actual icon/splash display, or spoken TalkBack focus order. Those physical-device checks remain **Not run** for the released APK.
