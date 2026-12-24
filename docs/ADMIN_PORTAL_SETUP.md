# Admin portal: first setup

Do this once. It takes place in the live project `kaammitra-c4b5f`. To try the portal without any of this, see "Admin portal" in the main README.

**You need:** the Blaze plan, your phone with an authenticator app (for example Google Authenticator), and a work email address.

## 1. Turn on staff login

1. Firebase console > **Authentication > Settings**: choose **Upgrade to Identity Platform**. The authenticator app needs it.
2. Leave the rest. The script in step 5 turns on email login and the authenticator app.

## 2. Create the web app and its address

1. Firebase console > **Project settings > Your apps > Add app > Web**. Name it `KaamMitra Admin`. Do not tick Firebase Hosting.
2. Copy `apiKey` and `appId` into `apps/admin/src/config/firebase.ts`.
3. In the project folder:

```bash
npx firebase-tools@15.40.0 login
npx firebase-tools@15.40.0 hosting:sites:create kaammitra-c4b5f-admin
```

## 3. Protect it from other websites (App Check)

1. Google Cloud console > **Security > reCAPTCHA**: create a key of type **Website** for the domain `kaammitra-c4b5f-admin.web.app`. Leave the checkbox challenge off.
2. Copy the key ID into `recaptchaSiteKey` in `apps/admin/src/config/firebase.ts`.
3. Firebase console > **App Check > Apps > KaamMitra Admin**: register it with **reCAPTCHA Enterprise** and the same key ID.

These three values are not secret and may be committed.

## 4. Publish

```bash
npx firebase-tools@15.40.0 deploy --only firestore,storage,functions
bash scripts/deploy_admin.sh
```

## 5. Create the first Super Admin

```bash
brew install --cask gcloud-cli
gcloud auth login
node scripts/create_first_admin.mjs you@example.com "Your Name"
```

Then open https://kaammitra-c4b5f-admin.web.app, choose **Set or reset password**, open the link in the email, and sign in. The portal shows a QR code for your authenticator app.

**Invite a second Super Admin at once.** If the only one loses their phone, nobody can manage staff.

## 6. Put services and localities online

**Localities > Import CSV** and choose `data/localities.csv`. For services, open each one marked "In the app only" and save it.

## If something does not work

| Message | Reason |
|---|---|
| "The portal is not connected yet" | A value in `firebase.ts` is empty, or the portal was not published again |
| "This browser could not be verified" | Step 3: wrong key, wrong domain, or the app is not registered |
| "No access" | The email was not invited, or the account is disabled |
| No email arrives | Look in the spam folder. The sender is Firebase; you can change it under Authentication > Templates |
| "Something went wrong" when inviting | Google Cloud console > IAM: the service account of the functions needs the role **Firebase Authentication Admin** |
