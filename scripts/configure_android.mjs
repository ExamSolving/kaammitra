// Sets the app name and permissions in the files made by `flutter create`.
// Running it again changes nothing.
import { existsSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const android = process.argv[2];
if (!android) throw new Error('Usage: node configure_android.mjs <android folder>');

function edit(path, change) {
  if (!existsSync(path)) throw new Error(`Not found: ${path}`);
  const before = readFileSync(path, 'utf8');
  const after = change(before);
  if (after !== before) {
    writeFileSync(path, after);
    console.log(`Updated ${path}`);
  }
}

function replaceOnce(text, pattern, replacement, what) {
  if (!pattern.test(text)) {
    throw new Error(`The Flutter template has changed: could not find ${what}.`);
  }
  return text.replace(pattern, replacement);
}

edit(join(android, 'app/src/main/AndroidManifest.xml'), (text) => {
  let out = text;
  if (!out.includes('android:label="KaamMitra"')) {
    out = replaceOnce(out, /android:label="[^"]*"/, 'android:label="KaamMitra"', 'android:label');
  }
  if (!out.includes('android:allowBackup')) {
    // Private data must not be copied to a cloud backup of the phone.
    out = replaceOnce(out, /<application\b/, '<application\n        android:allowBackup="false"', '<application>');
  }
  if (!out.includes('android.permission.INTERNET')) {
    // The template gives internet access to debug builds only.
    out = replaceOnce(out, /^( *)<application\b/m, '$1<uses-permission android:name="android.permission.INTERNET"/>\n$1<application', '<application>');
  }
  return out;
});

// "in" is a Kotlin keyword, so a package such as in.kaammitra needs backticks.
const kotlin = join(android, 'app/src/main/kotlin');
for (const name of readdirSync(kotlin, { recursive: true })) {
  if (String(name).endsWith('.kt')) {
    edit(join(kotlin, String(name)), (text) => text.replace(/^package in\./m, 'package `in`.'));
  }
}
