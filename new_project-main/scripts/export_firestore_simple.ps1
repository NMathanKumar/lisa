# Simple Firestore Export Script for Windows
param(
    [string]$Command = "help"
)

function Show-Help {
    Write-Host "🚀 Firestore Export Tool" -ForegroundColor Blue
    Write-Host ""
    Write-Host "📋 Available Commands:" -ForegroundColor Yellow
    Write-Host "  help                    - Show this help message"
    Write-Host "  setup                   - Install dependencies"
    Write-Host "  console                 - Open Firebase Console"
    Write-Host "  node-export             - Export using Node.js script"
    Write-Host ""
    Write-Host "📁 Examples:" -ForegroundColor Yellow
    Write-Host "  .\export_firestore_simple.ps1 setup"
    Write-Host "  .\export_firestore_simple.ps1 console"
    Write-Host "  .\export_firestore_simple.ps1 node-export"
    Write-Host ""
}

function Install-Dependencies {
    Write-Host "🔧 Installing dependencies..." -ForegroundColor Blue
    
    try {
        $nodeVersion = node --version
        Write-Host "✅ Node.js found: $nodeVersion" -ForegroundColor Green
    } catch {
        Write-Host "❌ Node.js not found. Please install Node.js first:" -ForegroundColor Red
        Write-Host "   Download from: https://nodejs.org/" -ForegroundColor Yellow
        return
    }
    
    Write-Host "📦 Installing Firebase CLI..." -ForegroundColor Blue
    try {
        npm install -g firebase-tools
        Write-Host "✅ Firebase CLI installed successfully" -ForegroundColor Green
    } catch {
        Write-Host "❌ Failed to install Firebase CLI" -ForegroundColor Red
        return
    }
    
    Write-Host "📦 Installing project dependencies..." -ForegroundColor Blue
    try {
        npm install
        Write-Host "✅ Project dependencies installed" -ForegroundColor Green
    } catch {
        Write-Host "❌ Failed to install project dependencies" -ForegroundColor Red
        return
    }
    
    Write-Host ""
    Write-Host "🎉 Setup completed successfully!" -ForegroundColor Green
    Write-Host "Next steps:" -ForegroundColor Yellow
    Write-Host "1. Get your service account key from Firebase Console" -ForegroundColor Yellow
    Write-Host "2. Place it as 'serviceAccountKey.json' in the project root" -ForegroundColor Yellow
    Write-Host "3. Update the database URL in the export script" -ForegroundColor Yellow
}

function Open-FirebaseConsole {
    Write-Host "🌐 Opening Firebase Console..." -ForegroundColor Blue
    Start-Process "https://console.firebase.google.com"
    Write-Host "✅ Firebase Console opened in your browser" -ForegroundColor Green
    Write-Host ""
    Write-Host "📋 Manual Export Steps:" -ForegroundColor Yellow
    Write-Host "1. Select your project" -ForegroundColor Yellow
    Write-Host "2. Go to Firestore Database" -ForegroundColor Yellow
    Write-Host "3. Click '...' menu next to your database" -ForegroundColor Yellow
    Write-Host "4. Select 'Export data'" -ForegroundColor Yellow
    Write-Host "5. Choose your Google Cloud Storage bucket" -ForegroundColor Yellow
    Write-Host "6. Select collections to export" -ForegroundColor Yellow
    Write-Host "7. Click 'Export'" -ForegroundColor Yellow
}

function Export-WithNode {
    Write-Host "📦 Exporting with Node.js script..." -ForegroundColor Blue
    
    if (-not (Test-Path "serviceAccountKey.json")) {
        Write-Host "❌ Service account key not found!" -ForegroundColor Red
        Write-Host ""
        Write-Host "📋 To get your service account key:" -ForegroundColor Yellow
        Write-Host "1. Go to Firebase Console" -ForegroundColor Yellow
        Write-Host "2. Project Settings > Service Accounts" -ForegroundColor Yellow
        Write-Host "3. Click 'Generate New Private Key'" -ForegroundColor Yellow
        Write-Host "4. Save as 'serviceAccountKey.json' in project root" -ForegroundColor Yellow
        Write-Host "5. Update database URL in scripts/export_firestore.js" -ForegroundColor Yellow
        return
    }
    
    Write-Host "📋 Node.js Export Options:" -ForegroundColor Yellow
    Write-Host "1. Export all collections (JSON)" -ForegroundColor Yellow
    Write-Host "2. Export specific collections (JSON)" -ForegroundColor Yellow
    Write-Host "3. Export specific collections (CSV)" -ForegroundColor Yellow
    Write-Host ""
    
    $choice = Read-Host "Enter your choice (1, 2, or 3)"
    
    if ($choice -eq "1") {
        Write-Host "Exporting all collections..." -ForegroundColor Blue
        node scripts/export_firestore.js all
    }
    elseif ($choice -eq "2") {
        $collections = Read-Host "Enter collection names (comma-separated)"
        Write-Host "Exporting collections: $collections" -ForegroundColor Blue
        node scripts/export_firestore.js json $collections
    }
    elseif ($choice -eq "3") {
        $collections = Read-Host "Enter collection names (comma-separated)"
        Write-Host "Exporting collections to CSV: $collections" -ForegroundColor Blue
        node scripts/export_firestore.js csv $collections
    }
    else {
        Write-Host "Invalid choice" -ForegroundColor Red
    }
}

# Main execution
switch ($Command.ToLower()) {
    "help" { Show-Help }
    "setup" { Install-Dependencies }
    "console" { Open-FirebaseConsole }
    "node-export" { Export-WithNode }
    default {
        Write-Host "Unknown command: $Command" -ForegroundColor Red
        Write-Host ""
        Show-Help
    }
} 