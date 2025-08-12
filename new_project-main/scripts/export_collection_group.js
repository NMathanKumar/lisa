const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

console.log('🚀 Firestore Collection Group Export');
console.log('');

// Ensure service account key exists in project root
const serviceKeyPath = path.join(__dirname, '..', 'serviceAccountKey.json');
if (!fs.existsSync(serviceKeyPath)) {
  console.error('❌ serviceAccountKey.json not found in project root');
  console.error('👉 Download from Firebase Console > Project Settings > Service Accounts');
  console.error('👉 Save as serviceAccountKey.json in the project root');
  process.exit(1);
}

// Initialize Admin SDK (databaseURL not required for Firestore)
const serviceAccount = require(serviceKeyPath);
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
});

const db = admin.firestore();

async function exportCollectionGroups(groups) {
  const timestamp = new Date().toISOString().replace(/[:.]/g, '-');
  const exportsDir = path.join(__dirname, '..', 'exports');
  if (!fs.existsSync(exportsDir)) {
    fs.mkdirSync(exportsDir, { recursive: true });
  }

  const output = {};

  for (const groupName of groups) {
    console.log(`📁 Exporting collection group: ${groupName}`);
    const docs = [];
    const snapshot = await db.collectionGroup(groupName).get();
    snapshot.forEach((doc) => {
      docs.push({
        id: doc.id,
        path: doc.ref.path,
        data: doc.data(),
        createTime: doc.createTime?.toDate?.()?.toISOString(),
        updateTime: doc.updateTime?.toDate?.()?.toISOString(),
      });
    });
    output[groupName] = docs;
    console.log(`✅ ${groupName}: ${docs.length} documents`);
  }

  const file = path.join(exportsDir, `collection_groups_${timestamp}.json`);
  fs.writeFileSync(file, JSON.stringify(output, null, 2));
  console.log(`\n✅ Export written to: ${file}`);
  return file;
}

async function main() {
  const arg = process.argv[2] || 'instant,slot,in_progress';
  const groups = arg.split(',').map((s) => s.trim()).filter(Boolean);
  await exportCollectionGroups(groups);
}

if (require.main === module) {
  main().catch((e) => {
    console.error('❌ Export failed:', e);
    process.exit(1);
  });
}

module.exports = { exportCollectionGroups };

