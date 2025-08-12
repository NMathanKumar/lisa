# 🔥 Firestore Data Export Guide

This guide provides multiple methods to export your Firestore data for backup, analysis, or migration purposes.

## 📋 Quick Start (Recommended)

### Method 1: Firebase Console (Easiest)
1. **Open Firebase Console**: Go to [console.firebase.google.com](https://console.firebase.google.com)
2. **Select your project** and navigate to Firestore Database
3. **Click the "..." menu** (three dots) next to your database
4. **Select "Export data"**
5. **Choose your Google Cloud Storage bucket**
6. **Select collections** you want to export
7. **Click "Export"**

### Method 2: PowerShell Script (Windows)
```powershell
# Run the PowerShell script
.\scripts\export_firestore.ps1 setup
.\scripts\export_firestore.ps1 console
.\scripts\export_firestore.ps1 node-export
```

## 🛠️ Detailed Setup Instructions

### Prerequisites
- ✅ Firebase project access
- ✅ Node.js installed (for script-based export)
- ✅ Service account key (for Node.js export)

### Step 1: Install Dependencies
```bash
# Install Firebase CLI globally
npm install -g firebase-tools

# Install project dependencies
npm install
```

### Step 2: Get Service Account Key
1. Go to [Firebase Console](https://console.firebase.google.com)
2. Select your project
3. Go to **Project Settings** (gear icon)
4. Click **Service Accounts** tab
5. Click **Generate New Private Key**
6. Save the downloaded file as `serviceAccountKey.json` in your project root

### Step 3: Update Configuration
Edit `scripts/export_firestore.js` and update:
```javascript
const serviceAccount = require('../serviceAccountKey.json');

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  databaseURL: 'https://YOUR-PROJECT-ID.firebaseio.com' // Replace with your project ID
});
```

## 📊 Export Methods

### 1. Firebase Console Export
**Best for**: One-time exports, large datasets
**Format**: JSON files in Google Cloud Storage
**Steps**:
1. Open Firebase Console
2. Go to Firestore Database
3. Click "..." → "Export data"
4. Select storage bucket and collections
5. Wait for export to complete

### 2. Node.js Script Export
**Best for**: Automated exports, specific collections, local files
**Format**: JSON or CSV files locally

```bash
# Export all collections
node scripts/export_firestore.js all

# Export specific collections to JSON
node scripts/export_firestore.js json users,orders,customer_appointments

# Export specific collections to CSV
node scripts/export_firestore.js csv users,orders
```

### 3. Firebase CLI Export
**Best for**: Command-line automation, CI/CD pipelines
**Format**: JSON files in Google Cloud Storage

```bash
# Login to Firebase
firebase login

# Export to Cloud Storage
firebase firestore:export gs://your-bucket-name
```

## 📁 Export File Structure

### JSON Export Structure
```json
{
  "collection_name": [
    {
      "id": "document_id",
      "data": {
        "field1": "value1",
        "field2": "value2",
        "nested": {
          "field3": "value3"
        }
      },
      "createTime": "2024-01-01T00:00:00.000Z",
      "updateTime": "2024-01-01T00:00:00.000Z"
    }
  ]
}
```

### CSV Export Structure
- Flattened nested objects with dot notation
- One row per document
- Headers: id, field1, field2, nested.field3, etc.

## 🔧 Troubleshooting

### Common Issues

#### 1. "Service account key not found"
**Solution**: Download service account key from Firebase Console and place as `serviceAccountKey.json`

#### 2. "Permission denied"
**Solution**: Ensure service account has Firestore read permissions

#### 3. "Database URL not found"
**Solution**: Update the database URL in the script with your project ID

#### 4. "Collection not found"
**Solution**: Verify collection names exist in your Firestore database

### Error Messages
- `[cloud_firestore/not-found]`: Document/collection doesn't exist
- `[cloud_firestore/permission-denied]`: Insufficient permissions
- `[cloud_firestore/unavailable]`: Service temporarily unavailable

## 📈 Export Best Practices

### 1. Choose the Right Method
- **Small datasets** (< 1GB): Use Node.js script for local files
- **Large datasets** (> 1GB): Use Firebase Console or CLI
- **Automated exports**: Use Node.js script with cron jobs

### 2. Data Organization
- Export related collections together
- Use meaningful file names with timestamps
- Keep exports organized in folders

### 3. Security
- Never commit service account keys to version control
- Use environment variables for sensitive data
- Regularly rotate service account keys

### 4. Performance
- Export during off-peak hours
- Use pagination for large collections
- Monitor export progress

## 🚀 Advanced Usage

### Automated Exports
Create a cron job for regular backups:
```bash
# Daily backup at 2 AM
0 2 * * * cd /path/to/project && node scripts/export_firestore.js all
```

### Selective Exports
Export only specific data:
```bash
# Export only user data
node scripts/export_firestore.js json users

# Export only recent orders
node scripts/export_firestore.js json orders
```

### Custom Formats
Modify the script to export in other formats (XML, Excel, etc.)

## 📞 Support

If you encounter issues:
1. Check the troubleshooting section above
2. Verify your Firebase project configuration
3. Ensure all dependencies are installed
4. Check Firebase Console for any service issues

## 🔄 Import Data Back

To import exported data back to Firestore:
1. Use Firebase Console import feature
2. Use Firebase CLI import command
3. Create a custom import script using firebase-admin

---

**Note**: Always test exports on a small dataset first before running on production data. 