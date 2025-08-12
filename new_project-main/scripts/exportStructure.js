const admin = require("firebase-admin");
const fs = require("fs");
const path = require("path");

// Path to your service account key
const serviceAccount = require("C:/Users/nmadh/Downloads/thozhantechnician-firebase-adminsdk-fbsvc-257c583208.json");

console.log('🔍 Exporting Database Structure...');
console.log('');

// Initialize Firebase Admin
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  databaseURL: 'https://thozhantechnician.firebaseio.com'
});

const db = admin.firestore();

// Function to get field names from an object
function getFieldNames(obj, prefix = '') {
  const fields = [];
  for (const [key, value] of Object.entries(obj)) {
    const fieldName = prefix ? `${prefix}.${key}` : key;
    if (value && typeof value === 'object' && !Array.isArray(value) && !(value instanceof Date)) {
      fields.push(...getFieldNames(value, fieldName));
    } else {
      fields.push(fieldName);
    }
  }
  return fields;
}

async function exportStructure() {
  try {
    let structure = {};

    console.log('📁 Analyzing collections...');
    const collections = await db.listCollections();
    console.log(`Found ${collections.length} collections`);
    console.log('');

    for (const collection of collections) {
      console.log(`📁 Analyzing: ${collection.id}`);
      
      try {
        const snapshot = await collection.get();
        const documents = [];
        
        snapshot.forEach(doc => {
          const docData = doc.data();
          const fields = getFieldNames(docData);
          
          documents.push({
            id: doc.id,
            fields: fields,
            fieldCount: fields.length,
            hasData: Object.keys(docData).length > 0
          });
        });
        
        structure[collection.id] = {
          documentCount: snapshot.size,
          documents: documents,
          allFields: [...new Set(documents.flatMap(doc => doc.fields))]
        };
        
        console.log(`✅ ${collection.id}: ${snapshot.size} documents, ${structure[collection.id].allFields.length} unique fields`);
        
      } catch (error) {
        console.log(`❌ Error analyzing ${collection.id}: ${error.message}`);
        structure[collection.id] = { error: error.message };
      }
    }

    // Create exports directory if it doesn't exist
    const exportsDir = path.join(__dirname, '..', 'exports');
    if (!fs.existsSync(exportsDir)) {
      fs.mkdirSync(exportsDir, { recursive: true });
    }

    // Save structure to file
    const timestamp = new Date().toISOString().replace(/[:.]/g, '-');
    const filename = `database_structure_${timestamp}.json`;
    const filepath = path.join(exportsDir, filename);
    
    fs.writeFileSync(filepath, JSON.stringify(structure, null, 2));
    
    console.log('');
    console.log('📊 Structure Analysis Summary:');
    console.log(`✅ Total collections: ${collections.length}`);
    console.log(`✅ Structure file: ${filepath}`);
    console.log('');
    
    // Show detailed structure
    console.log('📋 Database Structure:');
    for (const [collectionName, info] of Object.entries(structure)) {
      if (info.error) {
        console.log(`   ${collectionName}: Error - ${info.error}`);
      } else {
        console.log(`   ${collectionName}:`);
        console.log(`     Documents: ${info.documentCount}`);
        console.log(`     Fields: ${info.allFields.join(', ')}`);
      }
      console.log('');
    }
    
    return filepath;
    
  } catch (error) {
    console.error('❌ Structure export failed:', error);
    throw error;
  }
}

// Run the structure export
exportStructure().catch(console.error); 