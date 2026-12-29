# Mobile export

Use the official Godot 4.7.2 editor and matching export templates. Open the project under `godot/`. The public app does not contain a production ad provider or signing credentials. Save files are local. Release downloads use the separate Android application ID `tw.mars.sevendistrictreckoning.open`.

## Android

Install JDK 21 and Android SDK 36, then set their paths in the Godot editor. For the standalone APK choose **Android APK unsigned** in Project → Export. Set your own application ID before installing a development build. Export the release APK, align it and sign it locally with your own Android key. Keep private keys outside this project.

For a Gradle AAB install the matching Android build template before export. To opt into Play Games, see [the integration guide](../tools/play-games/README.md). Its default configuration disables online access. Run the installer on a disposable copy after installing the Gradle template, and build with Gradle. Only enable networking and configure application IDs in your private copy if you are setting up your own Play Games project.

## iOS

Choose **iOS Xcode unsigned** and supply your own team and bundle ID. Export the Xcode project, open SevenDistrict.xcodeproj on a Mac, verify the five languages under the app target and select your development signing team. Choose an iPhone or iPad and run. Source includes no certificate or profile.
