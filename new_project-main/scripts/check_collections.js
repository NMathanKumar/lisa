// Simple script to check Firestore collections
// This uses the Firebase client SDK instead of admin SDK

const { initializeApp } = require('firebase/app');
const { getFirestore, collection, getDocs } = require('firebase/firestore');

// Your Firebase config (from firebase_options.dart)
const firebaseConfig = {
  apiKey: 'AIzaSyD_abSCk1u6RBEJiHK0cbdJw4LhoOYQOKA',
  appId: '1:165330264713:android:7fcab510aa09530918dc58',
  messagingSenderId: '165330264713',
  projectId: 'thozhantechnician',
  storageBucket: 'thozhantechnician.appspot.com',
};

console.log('🚀 Checking Firestore Collections');
console.log('');

// Initialize Firebase
const app = initializeApp(firebaseConfig);
const db = getFirestore(app);

async function checkCollections() {
  try {
    console.log('📁 Available Collections:');
    console.log('');
    
    // List of collections to check (based on your app structure)
    const collectionsToCheck = [
      'customers',
      'customer_appointments', 
      'shared_resources',
      'users',
      'orders',
      'appointments'
    ];
    
    for (const collectionName of collectionsToCheck) {
      try {
        const querySnapshot = await getDocs(collection(db, collectionName));
        console.log(`✅ ${collectionName}: ${querySnapshot.size} documents`);
        
        // Show first few documents
        if (querySnapshot.size > 0) {
          console.log(`   Sample documents:`);
          querySnapshot.forEach((doc, index) => {
            if (index < 3) { // Show first 3 documents
              console.log(`   - ${doc.id}: ${JSON.stringify(doc.data()).substring(0, 100)}...`);
            }
          });
          if (querySnapshot.size > 3) {
            console.log(`   ... and ${querySnapshot.size - 3} more documents`);
          }
        }
        console.log('');
      } catch (error) {
        console.log(`❌ ${collectionName}: Error - ${error.message}`);
        console.log('');
      }
    }
    
    console.log('📋 Next Steps:');
    console.log('1. Check the customer_appointments collection structure');
    console.log('2. Look for the slot/slot document that\'s missing');
    console.log('3. Compare with your code expectations');
    
  } catch (error) {
    console.error('❌ Error checking collections:', error);
  }
}

// Run the check
checkCollections(); 