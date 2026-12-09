# DeviceDesk Phones for iPhone and iPad

Native SwiftUI client for the **Phone inventory** section only. Minimum iOS/iPadOS 16. This project contains no copied inventory, real account passwords, server private keys or external package dependencies.

## Included

- Existing DeviceDesk email/password sign-in and sign-out.
- Live, read-only phone inventory with extensions, names, model, serial and instance ID.
- Search, ascending/descending sorting, pull-to-refresh and duplicate serial warnings.
- Detail screens with selectable text and clinic information as returned by the phone API.
- Admin-only password display with a reveal/hide button. The server also omits password values for other roles.
- Configurable HTTPS server address, initially `https://devicedesk.example.com:5443`.
- An ephemeral session: account passwords, cookies and phone data are not persisted to disk by the app. Only the server address is stored. Sign in again after restarting the app.
- iPhone and iPad layout, Dynamic Type, VoiceOver labels and local-network permission explanation.

## Build an unsigned IPA for SideStore

The included GitHub Actions workflow runs on a macOS runner, executes unit tests, builds an unsigned **physical-device** archive, and packages `Payload/PhoneInventory.app` into `DeviceDesk-Phones-unsigned.ipa`. No Apple signing secrets are required in GitHub.

1. Push this folder, including `.github/workflows/build-ipa.yml`, to the repository root on the `main` branch.
2. Open the repository’s **Actions → Build SideStore IPA** run.
3. Once the run succeeds, download **DeviceDesk-Phones-SideStore** under Artifacts and extract the `.ipa` from that ZIP.
4. Transfer the IPA to your iPhone, then use **SideStore → My Apps → +** to import it. SideStore handles signing with your account.
5. Sign in with your DeviceDesk account after configuring the HTTPS server address and local-network/certificate access.

An unsigned IPA is not directly installable by tapping it in Files. It must pass through SideStore’s signing and installation process. A successful workflow build is required before an IPA exists; source ZIP files are not IPA files.

SideStore reference: https://docs.sidestore.io/docs/faq.html

## Build and install on a Mac

1. Copy this folder to a Mac with Xcode and open **PhoneInventory.xcodeproj**.
2. Select the **PhoneInventory** target, then **Signing & Capabilities**. Choose your Apple development team and an available bundle identifier if required.
3. Choose an iPhone/iPad simulator or connect your physical device. For a physical iPhone, enable Developer Mode if Xcode asks.
4. Build and run with **Product → Run**. For tests, select **Product → Test**.
5. Allow Local Network access when prompted. Enter your existing DeviceDesk account credentials.

For distribution to other employees, your Apple administrator can sign and distribute the app through the organization's approved TestFlight, MDM or other supported distribution process. This folder is source code, not a signed `.ipa`.

## Network and HTTPS setup

The phone must be able to reach the hosting PC on TCP 5443, through the organization's Wi-Fi or approved VPN. A private server address is not reachable from ordinary cellular data by itself. Keep the DeviceDesk hosting PC online.

The current server uses a self-signed HTTPS certificate. The native app performs normal iOS certificate validation and does not bypass trust checks. Ask IT to configure an iOS-trusted server certificate, normally using the organization's CA deployed through MDM. The certificate must cover the exact IP address or hostname entered in the app. An untrusted certificate produces an actionable error on the sign-in screen.

Apple references:
- Local network permission: https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy
- Certificate profile trust: https://support.apple.com/en-us/102390
- Running and signing an app on a device: https://help.apple.com/xcode/mac/current/en.lproj/dev5a825a1ca.html

## Server contract

Uses only `POST /api/login`, `GET /api/me`, `GET /api/phones` and `POST /api/logout`, with the existing secure session cookie. It does not request or modify general devices, clinics, stock, repairs or tasks. No backend changes are required.

## Validation status

Project structure, assets and API compatibility were checked on Windows. Swift compilation, XCTest execution, simulator appearance and physical-device installation require Xcode on a Mac and have **not** been verified here. Run the included tests and a device smoke test before distributing the app.
