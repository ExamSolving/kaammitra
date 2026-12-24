# Going live: checklist

The emulator runs the same functions and database rules as the live project. The points below cannot be tested there. Plan one to two weeks for them **before** the launch. Each module adds its own lines.

## 1. Prepare

- [ ] All checks pass: `bash scripts/test_backend.sh`, `bash scripts/test_admin.sh`, `bash scripts/setup_mobile.sh`
- [ ] Firebase console: plan is **Blaze**, with a budget alert
- [ ] Phone login allows India only, with a test number for the store review
- [ ] Release signing key exists and its SHA-256 fingerprint is in Firebase

## 2. Deploy

```bash
npx firebase-tools@15.40.0 deploy --only firestore,functions
bash scripts/deploy_admin.sh
```

- [ ] `functions:artifacts:setpolicy --location asia-south1 --days 1` was run once, so old deploy files do not cost money
- [ ] `docs/ADMIN_PORTAL_SETUP.md` is finished

## 3. Check on the live project

| Check | Module | Why the emulator cannot show it |
|---|---|---|
| [ ] SMS code arrives on Jio, Airtel, Vi and BSNL | M03 | No SMS is sent locally |
| [ ] App from the Play test track passes App Check | M02 | The check is skipped locally |
| [ ] A changed or copied app is refused | M02 | Same |
| [ ] The app shows a new catalogue after a change in the portal | M04 | Test it with a real phone |
| [ ] Approximate location works outdoors in Padrauna | M04 | Needs a real phone there |
| [ ] "Add exact location" is correct within about 20 m at three houses; it also behaves well with only approximate permission | M06 | Needs real GPS |
| [ ] An address saved without internet arrives later | M06 | Test with airplane mode |
| [ ] Staff password email arrives | M05 | No email is sent locally |
| [ ] Login with the authenticator app, also after "New phone" | M05 | No authenticator locally |
| [ ] A disabled staff member is locked out at once | M05 | Repeat with real sessions |
| [ ] The database indexes are ready; audit log filters work | M05 | The emulator needs no indexes |
| [ ] Two active Super Admins exist | M05 | – |

## 4. Before inviting people

- [ ] The locality list was checked by someone from Padrauna
- [ ] A lawyer approved the privacy notice and terms
- [ ] A native speaker checked the Hindi text
- [ ] A backup was restored into a test database once
