// Run once by the owner, to prepare the login of the admin portal and to invite
// the first Super Admin. Everybody else is invited in the portal.
//   node scripts/create_first_admin.mjs you@example.com "Your Name"
import { execFileSync } from 'node:child_process';
import { createHash, randomUUID } from 'node:crypto';
import { fileURLToPath } from 'node:url';

const PROJECT = 'kaammitra-c4b5f';
const AUTH = 'https://identitytoolkit.googleapis.com';
const DATABASE = `projects/${PROJECT}/databases/(default)/documents`;

/** The same rule as staffUid in functions/src/staff/manage_staff.ts. */
export const staffUid = (email) =>
  `s_${createHash('sha256').update(email).digest('hex').slice(0, 24)}`;

const text = (value) => ({ stringValue: value });
const map = (fields) => ({ mapValue: { fields } });

export async function createFirstAdmin({ email, name, token, send = fetch, now = new Date() }) {
  const request = async (method, url, body) => {
    const response = await send(url, {
      method,
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
        'X-Goog-User-Project': PROJECT,
      },
      ...(body && { body: JSON.stringify(body) }),
    });
    const result = await response.json();
    if (!response.ok) throw new Error(result.error?.message ?? `Google answered ${response.status}.`);
    return result;
  };

  const config = await request('GET', `${AUTH}/admin/v2/projects/${PROJECT}/config`);
  if (config.subtype !== 'IDENTITY_PLATFORM') {
    throw new Error('Upgrade first: Firebase console > Authentication > Settings > "Upgrade to Identity Platform".');
  }

  const existing = await request('POST', `https://firestore.googleapis.com/v1/${DATABASE}:runQuery`, {
    structuredQuery: {
      from: [{ collectionId: 'admin_users' }],
      where: { fieldFilter: { field: { fieldPath: 'role' }, op: 'EQUAL', value: text('super_admin') } },
      limit: 1,
    },
  });
  if (existing.some((row) => row.document)) {
    throw new Error('A Super Admin already exists. Invite other people in the admin portal.');
  }

  // Email login and the authenticator app. Other second factors stay unchanged.
  const others = (config.mfa?.providerConfigs ?? []).filter((item) => !item.totpProviderConfig);
  await request('PATCH', `${AUTH}/admin/v2/projects/${PROJECT}/config?updateMask=signIn.email,mfa`, {
    signIn: { email: { enabled: true, passwordRequired: true } },
    mfa: { ...config.mfa, providerConfigs: [...others, { state: 'ENABLED', totpProviderConfig: { adjacentIntervals: 1 } }] },
  });

  const uid = staffUid(email);
  try {
    await request('POST', `${AUTH}/v1/projects/${PROJECT}/accounts`, { localId: uid, email, displayName: name });
  } catch (error) {
    // Left over from an earlier attempt that stopped half way.
    if (!String(error.message).startsWith('DUPLICATE_LOCAL_ID')) throw error;
  }

  const at = { timestampValue: now.toISOString() };
  const schemaVersion = { integerValue: '1' };
  await request('POST', `https://firestore.googleapis.com/v1/${DATABASE}:commit`, {
    writes: [
      {
        update: {
          name: `${DATABASE}/admin_users/${uid}`,
          fields: {
            email: text(email),
            displayName: text(name),
            role: text('super_admin'),
            zoneIds: { arrayValue: {} },
            status: text('invited'),
            mfaEnrolled: { booleanValue: false },
            invitedBy: text('setup_script'),
            lastLoginAt: { nullValue: null },
            createdAt: at,
            updatedAt: at,
            schemaVersion,
          },
        },
        currentDocument: { exists: false },
      },
      {
        update: {
          name: `${DATABASE}/audit_logs/${randomUUID()}`,
          fields: {
            actorId: text('setup_script'),
            actorName: text('Setup script'),
            actorRole: text('owner'),
            action: text('staff.invite'),
            targetType: text('admin_users'),
            targetId: text(uid),
            reason: text('First Super Admin, created by the owner'),
            before: map({}),
            after: map({ role: text('super_admin'), status: text('invited') }),
            requestId: text('setup_script'),
            at,
            schemaVersion,
          },
        },
        currentDocument: { exists: false },
      },
    ],
  });
  return uid;
}

function accessToken() {
  try {
    return execFileSync('gcloud', ['auth', 'print-access-token'], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'] }).trim();
  } catch {
    throw new Error('Install the Google Cloud CLI (brew install --cask gcloud-cli) and run: gcloud auth login');
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [email = '', name = ''] = process.argv.slice(2).map((value) => value.trim());
  try {
    if (!/^\S+@\S+\.\S+$/.test(email) || name.length < 2) {
      throw new Error('Write it like this: node scripts/create_first_admin.mjs you@example.com "Your Name"');
    }
    await createFirstAdmin({ email: email.toLowerCase(), name, token: accessToken() });
    console.log(`Ready. Open the admin portal, choose "Set or reset password" and enter ${email.toLowerCase()}.`);
  } catch (error) {
    console.error(`Error: ${error.message}`);
    process.exitCode = 1;
  }
}
