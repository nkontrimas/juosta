# Juosta Sandbox for iPhone

Open **Juosta.xcodeproj** on a Mac with Xcode 15 or later. Select the **Juosta** scheme and an iPhone with iOS 16 or later, then press **⌘R**. For a physical iPhone, select your development team under **Signing & Capabilities**. Reuse your personalized bundle identifier if you used one for the previous build.

## Using the app

The app opens the live workspace at **https://sandbox.juosta.app/manojuosta**. Sign in using your authorized email and Cloudflare Access code. The embedded browser keeps its own persistent website session, so the first launch can ask you to sign in again even if Safari is signed in.

- **Workspace** shows the signed-in greeting, daily word, ordered widgets and charts. The shortcut row opens Flight Log, Cash Journal and Calendar when the corresponding applications are connected. Use **Customize widgets** for the sandbox's board editor.
- **Apps** shows the applications available to your account in sidebar order. Search by Lithuanian name or purpose, then tap a tile to open the live module. Tap **Manage Applications** to change your selection.
- **Account** opens profile, preferences, appearance, contact information, security, financial accounts, applications, and data import/export. Changes use the sandbox's own forms and save actions.
- **Account → App icon** lets you choose a light or dark Home Screen icon in Giria, Jūra, Lietuva, Aidas or Sodai. Choose **Lietuva → Light · Default** to restore the primary icon. iOS remembers your choice for this installation independently of the workspace appearance.

Oras retains Flight Log, Mileage, Status Timeline and flight entry. Upė retains General Ledger, Journal, Annual Review and its settings. Šaltinis retains Calendar, Journal and calendar entry. Export downloads that WebKit hands to the app open the iOS share sheet, including **Save to Files**. Onboarding, account verification and sign-out use the deployed website.

## Editing in Xcode

**WorkspaceViewController.swift** hosts the signed-in WebKit session, native iOS tab bar, secondary windows and file exports. **Mobile/Phone.js** and **Mobile/Phone.css** adapt the sandbox workspace, searchable app list, account settings index and module navigation to the Juosta II iPhone design. **Mobile/RiverPhone.js** and **Mobile/RiverPhone.css** adapt the same-origin Upė frame with a period picker, date headings within activity sections, record details and a journal entry sheet. The ledger keeps its existing calculations, entry validation and save flow. App names, symbols, order, widgets and module contents come from the signed-in workspace. The bundle contains no account snapshot or sign-in credentials.

## Device check

Sign in on your iPhone and compare one known record with the same account in the sandbox website. Open each connected module, test an account settings sheet, and try a file export in Šaltinis. The device needs network access for sign-in and workspace operations.


## Edge-to-edge layout and device unlock

The signed-in phone view extends the theme behind the status bar and home indicator. Safe-area insets position controls in portrait and landscape. Wide windows have a two-pane layout. Browsers that expose two horizontal viewport segments can place navigation and content on opposite sides of a hinge.

After sign-in on an iPhone with enrolled biometrics, choose **Enable Face ID** (or **Enable Touch ID** on supported models). Juosta then requires biometrics to reopen a saved session on launch or after backgrounding. **Account → Device unlock** lets you change that choice. When the sandbox session expires, complete Cloudflare sign-in again. Choosing **Sign in again with email** on the lock screen clears this app’s local website data before opening a fresh session.

### Verify on your Mac

1. Run the Juosta scheme. Sign in to the sandbox and enable biometrics.
2. Background and reopen the app. Cancel biometric authentication and verify that the workspace stays covered. Retry and authenticate.
3. Check the themed edges in portrait, landscape, and your largest available simulator. Verify that the profile button and bottom tabs remain fully tappable.
4. With biometric enrollment enabled in Simulator, exercise both matching and non-matching biometric responses. Use a physical iPhone for the final Face ID and app-switcher privacy check.
