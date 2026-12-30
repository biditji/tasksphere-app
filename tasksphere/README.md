# TaskSphere

Boards, chat, huddles and meetings in one place. A Flutter app for Android.

## Run it

```sh
. ~/dev-tools/env.sh        # puts flutter and adb on the PATH
flutter run                 # on the emulator or a phone with USB debugging
flutter test                # walks through every page, also on a small phone
flutter build apk --release # makes build/app/outputs/flutter-apk/app-release.apk
```

The sample content is dated around the day the app is first opened. To look at a certain moment while developing:

```sh
flutter run --dart-define=NOW=2026-12-28T10:30
```

## The idea

Every ticket is a numbered pool ball and keeps its colour for life. The app itself is black and white; colour comes only from the balls, the portraits, red for what needs attention, and green cloth for what gets delivered.

## Gestures

| Where | What to do |
| --- | --- |
| Home, Board | Scroll down: the bar rolls into the corner as a ball. Scroll up or tap it: it opens again |
| Home | Tilt the phone, or flick the balls |
| A ticket in a list | Pull right to deliver it, left to change the date |
| A ticket on the board | Hold it, then drop it into a pocket of the bar |
| An open ticket | Slide its ball to another stage, pull the page down to close it |
| A chat | Pull a message right to answer, left to see the times, tap twice for a heart, hold for more |
| A huddle | Throw the portraits around |
| Calendar | Hold an empty hour to draw a meeting, pull its lower edge to make it longer |

## Where things are

| Folder | What is in it |
| --- | --- |
| `lib/data` | Tickets, meetings and chats, the sample content, and the store that saves everything on the phone |
| `lib/pages` | One file per page or tray: home, board, chat, calendar, ticket, huddle, search and so on |
| `lib/shell` | What stays while pages change: the bar, the ticket in your hand, messages, the writing bar |
| `lib/look` | Shared parts: balls, portraits, springs, pages that grow, buttons, icons |
| `lib/theme.dart` | Colours for day and night, text styles |

## Not real yet

There is no server. Everything is sample content that is saved only on the phone. These parts look finished but only show what will happen:

- Google sign-in, and Google Meet links
- Voices in huddles, and answers in chats
- Connect Claude, attachments, new lists, and the tickets of the other lists

The places to connect a server are `Store` in `lib/data/store.dart` and `Sample` in `lib/data/sample.dart`.
