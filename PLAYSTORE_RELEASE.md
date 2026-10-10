# Play Store Release Guide (Flutter / Android)

## 1) Create upload keystore
Run in PowerShell (project root):

```powershell
keytool -genkeypair -v -keystore android\upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

## 2) Create `android/key.properties`
Copy from template:

```powershell
Copy-Item android\key.properties.example android\key.properties
```

Edit `android/key.properties` with your real passwords:

```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=upload
storeFile=upload-keystore.jks
```

## 3) Build Play Store bundle

```powershell
flutter build appbundle --release
```

Output:
- `build/app/outputs/bundle/release/app-release.aab`

## 4) Upload to Google Play Console
- Create app (if new)
- Internal testing track → Create release
- Upload `app-release.aab`

## Notes
- `android/key.properties` and `android/upload-keystore.jks` are ignored by git.
- Keep keystore and passwords in a secure backup. Losing them can block future app updates.
