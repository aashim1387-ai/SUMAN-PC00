# SUMAN's PC

A zero-install Windows 11 file server plus a full-screen Android shell for browsing and moving files over local Wi-Fi.

- **No browser bars or Chrome flags.** The Android app opens your server edge-to-edge and keeps the login cookie.
- **No Android Studio.** The included GitHub Actions workflow builds the APK in the cloud.
- **Local only.** Your phone talks directly to your PC on the same Wi-Fi network.

## What is in this folder

| File | What it does |
| --- | --- |
| `ShareFiles.bat` | Self-elevates, adds the TCP 8085 firewall rule, and starts the server |
| `server.ps1` | PowerShell `HttpListener` server: drives, folders, hidden files, thumbnails, video previews, range streaming, search, uploads, downloads, rename, new folder, Recycle Bin delete |
| `app/` | Android Java WebView shell: connection screen, saved cookie session, native downloads, file picker uploads, back navigation, offline screen |
| `github-workflows-build.yml` | Copy to `.github/workflows/build.yml` in your GitHub repository |
| `settings.gradle`, `build.gradle`, `gradle.properties` | Android Gradle project files |

## 1. Start the PC server

1. Put `ShareFiles.bat` and `server.ps1` in the same folder on your Windows 11 PC, for example `C:\SUMANS-PC\`.
2. Double-click **ShareFiles.bat**. Windows asks for administrator permission.
3. On the first run, set a password in the PC window. The server stores only a salted hash in `password.hash`.
4. Leave the window open. It prints the address to use on your phone, usually `http://192.168.0.155:8085`.

The server listens on TCP port 8085. If your PC's IP address changes, run `ipconfig` on the PC and enter the new address in the app.

To change the password later, stop the server, delete `password.hash`, and run `ShareFiles.bat` again.

## 2. Build the APK without Android Studio

1. Create a free private repository on GitHub, for example `pcfiles`.
2. Unzip `SUMANS-PC.zip`. On the repository page choose **Add file → Upload files**, drag in everything inside the `PCFilesApp` folder (including the hidden `.github` folder), and commit.
3. If the `.github` folder did not upload, open the **Actions** tab, choose **set up a workflow yourself**, replace the file contents with `github-workflows-build.yml`, and commit.
4. Open **Actions → Build APK → Run workflow**.
5. When the run finishes, download the **PCFiles-apk** artifact and unzip it. Inside is `app-debug.apk`.

The workflow uses JDK 17, Gradle 8.9, and Android Gradle Plugin 8.5.2. It needs no secrets.

## 3. Install and connect

1. Send `app-debug.apk` to your Android phone and tap it. Allow installs from that source when Android asks.
2. Open **SUMAN's PC**. Enter your PC address and port, or keep the default `192.168.0.155` / `8085`.
3. Sign in with the password from step 1. Your drives appear.
4. Your login cookie is kept, so you only sign in once unless you log out or the server restarts.

## Using the app

- **Browse:** tap a drive or folder. Use the view button to switch grid/list, the sort menu to reorder, and the hidden-files toggle to show or hide hidden items.
- **Search:** searches the current folder and everything below it, capped at 300 results. Each result shows the subfolder it was found in.
- **Photos and videos:** tap a photo or video to open the full-screen viewer. Pinch or double-tap to zoom photos, swipe between items, and use the video controls to seek. The server supports HTTP range requests for seeking.
- **Download:** tap the ⋯ menu on a file and choose **Download**. Files go to your phone's **Downloads** folder with a notification.
- **Upload:** tap **Upload** in a folder. The Android file picker opens; choose one or more files. Progress appears in the transfer tray.
- **Rename / New folder:** use the folder toolbar or the ⋯ menu. Names cannot contain `\ / : * ? " < > |`.
- **Delete:** tap ⋯ → **Delete**, or long-press items to select several and delete them together. Deletions go to the Windows Recycle Bin.
- **Back:** Android's back button closes the viewer, goes up a folder, or returns to the drive list.

## Protected locations

The phone cannot rename, delete, upload into, or create folders inside:

- `C:\Windows`
- `C:\Program Files` and `C:\Program Files (x86)`
- `C:\ProgramData`
- any drive root such as `C:\` or `D:\`

These restrictions are enforced by `server.ps1` for every write request.

## Troubleshooting

**The app says "Can't reach your PC"**

- Make sure the server window is still open on the PC.
- Make sure the phone and PC are on the same Wi-Fi network.
- On the PC, run `ipconfig` and check the IPv4 address matches the app's PC address.
- Check that Windows Firewall allows TCP 8085. `ShareFiles.bat` adds a rule named `SUMANS PC 8085` on first run.

**Forgot the password**

Stop the server, delete `password.hash`, and run `ShareFiles.bat` again.

**A very large file disappears instead of going to the Recycle Bin**

Windows may permanently delete files that are too large for the Recycle Bin. The server reports the result; it cannot recover a file after Windows removes it.

**The APK build fails**

Open the failed step in the GitHub Actions log and check the error. The workflow uses only the standard Android SDK and Gradle; no local installs are needed.
