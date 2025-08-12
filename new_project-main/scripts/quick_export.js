const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

// Simple export script - you'll need to add your service account key
console.log('🚀 Quick Firestore Export Tool');
console.log('');

// Check if service account key exists
if (!fs.existsSync('./serviceAccountKey.json')) {
  console.log('❌ serviceAccountKey.json not found!');
  console.log('');
  console.log('📋 To get your service account key:');
  console.log('1. Go to Firebase Console');
  console.log('2. Project Settings > Service Accounts');
  console.log('3. Click "Generate New Private Key"');
  console.log('4. Save as "serviceAccountKey.json" in this folder');
  console.log('5. Update the database URL below');
  console.log('');
  console.log('⚠️  Please add your service account key and update the database URL');
  process.exit(1);
}

// Initialize Firebase Admin SDK
const serviceAccount = require('../serviceAccountKey.json');

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  databaseURL: 'https://thozhantechnician.firebaseio.com'
});

const db = admin.firestore();

async function exportCollections() {
  try {
    console.log('📁 Starting export...');
    
    // Get all collections
    const collections = await db.listCollections();
    const exportData = {};
    
    for (const collection of collections) {
      console.log(`📁 Exporting: ${collection.id}`);
      const snapshot = await collection.get();
      const documents = [];
      
      snapshot.forEach(doc => {
        documents.push({
          id: doc.id,
          data: doc.data()
        });
      });
      
      exportData[collection.id] = documents;
      console.log(`✅ ${collection.id}: ${documents.length} documents`);
    }
    
    // Create exports directory
    const exportsDir = path.join(__dirname, '..', 'exports');
    if (!fs.existsSync(exportsDir)) {
      fs.mkdirSync(exportsDir, { recursive: true });
    }
    
    // Save to file
    const timestamp = new Date().toISOString().replace(/[:.]/g, '-');
    const filename = `firestore_export_${timestamp}.json`;
    const filepath = path.join(exportsDir, filename);
    
    fs.writeFileSync(filepath, JSON.stringify(exportData, null, 2));
    console.log('');
    console.log(`✅ Export completed: ${filepath}`);
    console.log('');
    console.log('📊 Collection Summary:');
    for (const [collectionName, documents] of Object.entries(exportData)) {
      console.log(`   ${collectionName}: ${documents.length} documents`);
    }
    
    return filepath;
  } catch (error) {
    console.error('❌ Export failed:', error);
    throw error;
  }
}

// Run the export
exportCollections().catch(console.error); 