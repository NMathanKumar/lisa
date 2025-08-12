const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

// Initialize Firebase Admin SDK
// You'll need to download your service account key from Firebase Console
// Go to Project Settings > Service Accounts > Generate New Private Key
const serviceAccount = require('../serviceAccountKey.json');

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  databaseURL: 'https://thozhantechnician.firebaseio.com'
});

const db = admin.firestore();

// Export all collections
async function exportAllCollections() {
  try {
    console.log('🚀 Starting Firestore export...');
    
    const collections = await db.listCollections();
    const exportData = {};
    
    for (const collection of collections) {
      console.log(`📁 Exporting collection: ${collection.id}`);
      const snapshot = await collection.get();
      const documents = [];
      
      snapshot.forEach(doc => {
        documents.push({
          id: doc.id,
          data: doc.data(),
          createTime: doc.createTime?.toDate?.()?.toISOString(),
          updateTime: doc.updateTime?.toDate?.()?.toISOString()
        });
      });
      
      exportData[collection.id] = documents;
    }
    
    // Save to file
    const timestamp = new Date().toISOString().replace(/[:.]/g, '-');
    const filename = `firestore_export_${timestamp}.json`;
    const filepath = path.join(__dirname, '..', 'exports', filename);
    
    // Create exports directory if it doesn't exist
    const exportsDir = path.join(__dirname, '..', 'exports');
    if (!fs.existsSync(exportsDir)) {
      fs.mkdirSync(exportsDir, { recursive: true });
    }
    
    fs.writeFileSync(filepath, JSON.stringify(exportData, null, 2));
    console.log(`✅ Export completed: ${filepath}`);
    
    return filepath;
  } catch (error) {
    console.error('❌ Export failed:', error);
    throw error;
  }
}

// Export specific collections
async function exportSpecificCollections(collections) {
  try {
    console.log(`🚀 Starting export for collections: ${collections.join(', ')}`);
    
    const exportData = {};
    
    for (const collectionName of collections) {
      console.log(`📁 Exporting collection: ${collectionName}`);
      const snapshot = await db.collection(collectionName).get();
      const documents = [];
      
      snapshot.forEach(doc => {
        documents.push({
          id: doc.id,
          data: doc.data(),
          createTime: doc.createTime?.toDate?.()?.toISOString(),
          updateTime: doc.updateTime?.toDate?.()?.toISOString()
        });
      });
      
      exportData[collectionName] = documents;
    }
    
    // Save to file
    const timestamp = new Date().toISOString().replace(/[:.]/g, '-');
    const filename = `firestore_export_${collections.join('_')}_${timestamp}.json`;
    const filepath = path.join(__dirname, '..', 'exports', filename);
    
    // Create exports directory if it doesn't exist
    const exportsDir = path.join(__dirname, '..', 'exports');
    if (!fs.existsSync(exportsDir)) {
      fs.mkdirSync(exportsDir, { recursive: true });
    }
    
    fs.writeFileSync(filepath, JSON.stringify(exportData, null, 2));
    console.log(`✅ Export completed: ${filepath}`);
    
    return filepath;
  } catch (error) {
    console.error('❌ Export failed:', error);
    throw error;
  }
}

// Export in CSV format
async function exportToCSV(collections) {
  try {
    console.log(`🚀 Starting CSV export for collections: ${collections.join(', ')}`);
    
    const csvData = {};
    
    for (const collectionName of collections) {
      console.log(`📁 Exporting collection to CSV: ${collectionName}`);
      const snapshot = await db.collection(collectionName).get();
      const documents = [];
      
      snapshot.forEach(doc => {
        const data = doc.data();
        // Flatten nested objects for CSV
        const flattened = flattenObject(data);
        flattened.id = doc.id;
        documents.push(flattened);
      });
      
      if (documents.length > 0) {
        const headers = Object.keys(documents[0]);
        const csvContent = [
          headers.join(','),
          ...documents.map(doc => 
            headers.map(header => 
              JSON.stringify(doc[header] || '')
            ).join(',')
          )
        ].join('\n');
        
        csvData[collectionName] = csvContent;
      }
    }
    
    // Save CSV files
    const timestamp = new Date().toISOString().replace(/[:.]/g, '-');
    const exportsDir = path.join(__dirname, '..', 'exports');
    if (!fs.existsSync(exportsDir)) {
      fs.mkdirSync(exportsDir, { recursive: true });
    }
    
    const savedFiles = [];
    for (const [collectionName, csvContent] of Object.entries(csvData)) {
      const filename = `${collectionName}_${timestamp}.csv`;
      const filepath = path.join(exportsDir, filename);
      fs.writeFileSync(filepath, csvContent);
      savedFiles.push(filepath);
      console.log(`✅ CSV export completed: ${filepath}`);
    }
    
    return savedFiles;
  } catch (error) {
    console.error('❌ CSV export failed:', error);
    throw error;
  }
}

// Helper function to flatten nested objects
function flattenObject(obj, prefix = '') {
  const flattened = {};
  
  for (const [key, value] of Object.entries(obj)) {
    const newKey = prefix ? `${prefix}.${key}` : key;
    
    if (value && typeof value === 'object' && !Array.isArray(value) && !(value instanceof Date)) {
      Object.assign(flattened, flattenObject(value, newKey));
    } else {
      flattened[newKey] = value;
    }
  }
  
  return flattened;
}

// Main execution
async function main() {
  const args = process.argv.slice(2);
  
  if (args.length === 0) {
    console.log('📋 Usage:');
    console.log('  node export_firestore.js all                    # Export all collections');
    console.log('  node export_firestore.js csv collection1,collection2  # Export specific collections to CSV');
    console.log('  node export_firestore.js json collection1,collection2 # Export specific collections to JSON');
    console.log('');
    console.log('📁 Example:');
    console.log('  node export_firestore.js all');
    console.log('  node export_firestore.js csv users,orders');
    console.log('  node export_firestore.js json customer_appointments');
    return;
  }
  
  const command = args[0];
  
  try {
    if (command === 'all') {
      await exportAllCollections();
    } else if (command === 'csv' || command === 'json') {
      if (!args[1]) {
        console.error('❌ Please specify collections to export');
        return;
      }
      
      const collections = args[1].split(',');
      
      if (command === 'csv') {
        await exportToCSV(collections);
      } else {
        await exportSpecificCollections(collections);
      }
    } else {
      console.error('❌ Invalid command. Use "all", "csv", or "json"');
    }
  } catch (error) {
    console.error('❌ Export failed:', error);
    process.exit(1);
  }
}

// Run the script
if (require.main === module) {
  main();
}

module.exports = {
  exportAllCollections,
  exportSpecificCollections,
  exportToCSV
}; 