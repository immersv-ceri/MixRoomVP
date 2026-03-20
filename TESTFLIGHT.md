# MixRoomVP – TestFlight Provisioning Guide

## Overview
Distribute MixRoomVP to **3 Apple Vision Pro** devices via TestFlight internal testing.

## Prerequisites
- Apple Developer Program membership ($99/yr)
- Xcode 16+ with visionOS 2.0 SDK
- All 3 Vision Pro devices registered in your developer account

## Device Registration
1. Go to [developer.apple.com/account/resources/devices](https://developer.apple.com/account/resources/devices)
2. Click **+** to register each Vision Pro
3. Enter the device UDID (Settings → General → About → tap Serial Number)
4. Device family will show as "Apple Vision" for both N301 and N107

## App Store Connect Setup
1. Create a new app: **MixRoom VP**
   - Bundle ID: `club.themixroom.MixRoomVP`
   - Platform: **visionOS**
2. Under **TestFlight → Internal Testing**, create a group
3. Add your 3 Apple ID testers to the group

## Build & Upload

```bash
# 1. Archive
xcodebuild archive \
  -project MixRoomVP.xcodeproj \
  -scheme MixRoomVP \
  -destination "generic/platform=visionOS" \
  -archivePath build/MixRoomVP.xcarchive \
  DEVELOPMENT_TEAM=YOUR_TEAM_ID

# 2. Export for TestFlight
xcodebuild -exportArchive \
  -archivePath build/MixRoomVP.xcarchive \
  -exportPath build/export \
  -exportOptionsPlist MixRoomVP/Configuration/ExportOptions.plist

# 3. Upload via Transporter or altool
xcrun altool --upload-app \
  -f build/export/MixRoomVP.ipa \
  -t visionos \
  -u your@apple.id \
  -p @keychain:AC_PASSWORD
```

Or simply use **Xcode → Product → Archive → Distribute App → TestFlight (Internal)**.

## Hardware Compatibility
| Device | Codename | Chip | Supported |
|--------|----------|------|-----------|
| Apple Vision Pro | N301 | M2 + R1 | Yes |
| Apple Vision Pro 2 | N107 | M4 + R2 | Yes |

Both devices run visionOS 2.x and support MV-HEVC hardware decoding,
spatial audio head-tracking, and full immersive spaces.

## Internal Testing Notes
- Internal testers receive builds **immediately** (no App Review wait)
- Maximum 100 internal testers per group
- Builds expire after 90 days
- Each build auto-increments via `manageAppVersionAndBuildNumber` in ExportOptions.plist
