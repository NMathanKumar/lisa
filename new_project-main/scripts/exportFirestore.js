const admin = require("firebase-admin");
const fs = require("fs");
const path = require("path");

// Path to your service account key
const serviceAccount = require("C:/Users/nmadh/Downloads/thozhantechnician-firebase-adminsdk-fbsvc-257c583208.json");

console.log('🚀 Starting Firestore Export...');
console.log('');

// Initialize Firebase Admin
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  databaseURL: 'https://thozhantechnician.firebaseio.com'
});

const db = admin.firestore();

async function exportFirestore() {
  try {
    let output = {};
    let totalDocuments = 0;

    console.log('📁 Getting collections...');
    const collections = await db.listCollections();
    console.log(`Found ${collections.length} collections`);
    console.log('');

    for (const collection of collections) {
      console.log(`📁 Exporting collection: ${collection.id}`);
      
      try {
        const snapshot = await collection.get();
        output[collection.id] = [];
        
        snapshot.forEach(doc => {
          output[collection.id].push({ 
            id: doc.id, 
            data: doc.data(),
            createTime: doc.createTime?.toDate?.()?.toISOString(),
            updateTime: doc.updateTime?.toDate?.()?.toISOString()
          });
        });
        
        console.log(`✅ ${collection.id}: ${snapshot.size} documents`);
        totalDocuments += snapshot.size;
        
      } catch (error) {
        console.log(`❌ Error exporting ${collection.id}: ${error.message}`);
        output[collection.id] = { error: error.message };
      }
    }

    // Create exports directory if it doesn't exist
    const exportsDir = path.join(__dirname, '..', 'exports');
    if (!fs.existsSync(exportsDir)) {
      fs.mkdirSync(exportsDir, { recursive: true });
    }

    // Save to file with timestamp
    const timestamp = new Date().toISOString().replace(/[:.]/g, '-');
    const filename = `firestore_export_${timestamp}.json`;
    const filepath = path.join(exportsDir, filename);
    
    fs.writeFileSync(filepath, JSON.stringify(output, null, 2));
    
    console.log('');
    console.log('📊 Export Summary:');
    console.log(`✅ Total collections: ${collections.length}`);
    console.log(`✅ Total documents: ${totalDocuments}`);
    console.log(`✅ Export file: ${filepath}`);
    console.log('');
    
    // Show collection summary
    console.log('📋 Collections exported:');
    for (const [collectionName, documents] of Object.entries(output)) {
      if (Array.isArray(documents)) {
        console.log(`   ${collectionName}: ${documents.length} documents`);
      } else {
        console.log(`   ${collectionName}: Error - ${documents.error}`);
      }
    }
    
    return filepath;
    
  } catch (error) {
    console.error('❌ Export failed:', error);
    throw error;
  }
}

// Run the export
exportFirestore().catch(console.error); 