# FireBarrier Windows (Flutter)

This folder contains a minimal Flutter app scaffolded to mirror the frontend's UI pages and routing.

Prerequisites
- Install Flutter (stable channel) with Windows desktop support enabled: https://flutter.dev/docs/get-started/install/windows
- Ensure `flutter doctor` shows Windows tools OK.

Run
1. Open PowerShell in this folder (`windows app`):

```powershell
cd "e:/sih program final/FireBarrier-main/windows app"
flutter pub get
flutter run -d windows
```

What is included
- `lib/main.dart`: Material App with named routes and a `Drawer` that matches the frontend's sidebar navigation.
- `lib/widgets/sidebar.dart`: Drawer widget used to navigate pages.
- `lib/pages/*`: `Dashboard`, `Analytics`, `Threats`, `BlockedIPs` pages with placeholder UI resembling the React frontend.
- `lib/utils/ws.dart`: Placeholder for websocket integration.

Notes
- This is a minimal port. To match the React frontend exactly, implement specific components, styles, charts, and websocket/API calls.
- For production packaging, follow Flutter's Windows build docs.
