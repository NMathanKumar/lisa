# Firestore Export Script for Windows
# This script provides an easy way to export Firestore data

param(
    [Parameter(Mandatory=$false)]
    [string]$Command = "help",
    
    [Parameter(Mandatory=$false)]
    [string]$Collections = ""
)

# Colors for output
$Red = "Red"
$Green = "Green"
$Yellow = "Yellow"
$Blue = "Blue"

function Write-ColorOutput {
    param(
        [string]$Message,
        [string]$Color = "White"
    )
    Write-Host $Message -ForegroundColor $Color
}

function Show-Help {
    Write-ColorOutput "🚀 Firestore Export Tool" $Blue
    Write-ColorOutput ""
    Write-ColorOutput "📋 Available Commands:" $Yellow
    Write-ColorOutput "  help                    - Show this help message"
    Write-ColorOutput "  setup                   - Install dependencies and setup"
    Write-ColorOutput "  console                 - Open Firebase Console"
    Write-ColorOutput "  cli-export              - Export using Firebase CLI"
    Write-ColorOutput "  node-export             - Export using Node.js script"
    Write-ColorOutput ""
    Write-ColorOutput "📁 Examples:" $Yellow
    Write-ColorOutput "  .\export_firestore.ps1 setup"
    Write-ColorOutput "  .\export_firestore.ps1 console"
    Write-ColorOutput "  .\export_firestore.ps1 cli-export"
    Write-ColorOutput "  .\export_firestore.ps1 node-export"
    Write-ColorOutput ""
    Write-ColorOutput "🔧 Prerequisites:" $Yellow
    Write-ColorOutput "  1. Firebase project access"
    Write-ColorOutput "  2. Service account key (for Node.js export)"
    Write-ColorOutput "  3. Firebase CLI (for CLI export)"
    Write-ColorOutput ""
}

function Install-Dependencies {
    Write-ColorOutput "🔧 Installing dependencies..." $Blue
    
    # Check if Node.js is installed
    try {
        $nodeVersion = node --version
        Write-ColorOutput "✅ Node.js found: $nodeVersion" $Green
    } catch {
        Write-ColorOutput "❌ Node.js not found. Please install Node.js first:" $Red
        Write-ColorOutput "   Download from: https://nodejs.org/" $Yellow
        return
    }
    
    # Install Firebase CLI
    Write-ColorOutput "📦 Installing Firebase CLI..." $Blue
    try {
        npm install -g firebase-tools
        Write-ColorOutput "✅ Firebase CLI installed successfully" $Green
    } catch {
        Write-ColorOutput "❌ Failed to install Firebase CLI" $Red
        return
    }
    
    # Install project dependencies
    Write-ColorOutput "📦 Installing project dependencies..." $Blue
    try {
        npm install
        Write-ColorOutput "✅ Project dependencies installed" $Green
    } catch {
        Write-ColorOutput "❌ Failed to install project dependencies" $Red
        return
    }
    
    Write-ColorOutput ""
    Write-ColorOutput "🎉 Setup completed successfully!" $Green
    Write-ColorOutput "Next steps:" $Yellow
    Write-ColorOutput "1. Get your service account key from Firebase Console" $Yellow
    Write-ColorOutput "2. Place it as 'serviceAccountKey.json' in the project root" $Yellow
    Write-ColorOutput "3. Update the database URL in the export script" $Yellow
}

function Open-FirebaseConsole {
    Write-ColorOutput "🌐 Opening Firebase Console..." $Blue
    Start-Process "https://console.firebase.google.com"
    Write-ColorOutput "✅ Firebase Console opened in your browser" $Green
    Write-ColorOutput ""
    Write-ColorOutput "📋 Manual Export Steps:" $Yellow
    Write-ColorOutput "1. Select your project" $Yellow
    Write-ColorOutput "2. Go to Firestore Database" $Yellow
    Write-ColorOutput "3. Click '...' menu next to your database" $Yellow
    Write-ColorOutput "4. Select 'Export data'" $Yellow
    Write-ColorOutput "5. Choose your Google Cloud Storage bucket" $Yellow
    Write-ColorOutput "6. Select collections to export" $Yellow
    Write-ColorOutput "7. Click 'Export'" $Yellow
}

function Export-WithCLI {
    Write-ColorOutput "🔥 Exporting with Firebase CLI..." $Blue
    
    # Check if user is logged in
    try {
        $user = firebase login:list
        if ($user -match "No authorized accounts") {
            Write-ColorOutput "🔐 Please login to Firebase first:" $Yellow
            firebase login
        }
    } catch {
        Write-ColorOutput "❌ Firebase CLI not available" $Red
        return
    }
    
    Write-ColorOutput "📋 CLI Export Options:" $Yellow
    Write-ColorOutput "1. Export to local file (JSON)" $Yellow
    Write-ColorOutput "2. Export to Google Cloud Storage" $Yellow
    Write-ColorOutput ""
    
    $choice = Read-Host "Enter your choice (1 or 2)"
    
    if ($choice -eq "1") {
        Write-ColorOutput "📁 Exporting to local file..." $Blue
        # This would require additional setup for local export
        Write-ColorOutput "⚠️  Local export requires additional configuration" $Yellow
        Write-ColorOutput "   Use the Node.js script instead for local export" $Yellow
    } elseif ($choice -eq "2") {
        Write-ColorOutput "☁️  Exporting to Google Cloud Storage..." $Blue
        Write-ColorOutput "   This will open the Firebase Console export page" $Yellow
        Start-Process "https://console.firebase.google.com"
    } else {
        Write-ColorOutput "❌ Invalid choice" $Red
    }
}

function Export-WithNode {
    Write-ColorOutput "📦 Exporting with Node.js script..." $Blue
    
    # Check if service account key exists
    if (-not (Test-Path "serviceAccountKey.json")) {
        Write-ColorOutput "❌ Service account key not found!" $Red
        Write-ColorOutput ""
        Write-ColorOutput "📋 To get your service account key:" $Yellow
        Write-ColorOutput "1. Go to Firebase Console" $Yellow
        Write-ColorOutput "2. Project Settings > Service Accounts" $Yellow
        Write-ColorOutput "3. Click 'Generate New Private Key'" $Yellow
        Write-ColorOutput "4. Save as 'serviceAccountKey.json' in project root" $Yellow
        Write-ColorOutput "5. Update database URL in scripts/export_firestore.js" $Yellow
        return
    }
    
    Write-ColorOutput "📋 Node.js Export Options:" $Yellow
    Write-ColorOutput "1. Export all collections (JSON)" $Yellow
    Write-ColorOutput "2. Export specific collections (JSON)" $Yellow
    Write-ColorOutput "3. Export specific collections (CSV)" $Yellow
    Write-ColorOutput ""
    
    $choice = Read-Host "Enter your choice (1, 2, or 3)"
    
    switch ($choice) {
        "1" {
            Write-ColorOutput "📁 Exporting all collections..." $Blue
            node scripts/export_firestore.js all
        }
        "2" {
            $collections = Read-Host "Enter collection names (comma-separated)"
            Write-ColorOutput "📁 Exporting collections: $collections" $Blue
            node scripts/export_firestore.js json $collections
        }
        "3" {
            $collections = Read-Host "Enter collection names (comma-separated)"
            Write-ColorOutput "📁 Exporting collections to CSV: $collections" $Blue
            node scripts/export_firestore.js csv $collections
        }
        default {
            Write-ColorOutput "❌ Invalid choice" $Red
        }
    }
}

# Main execution
switch ($Command.ToLower()) {
    "help" { Show-Help }
    "setup" { Install-Dependencies }
    "console" { Open-FirebaseConsole }
    "cli-export" { Export-WithCLI }
    "node-export" { Export-WithNode }
    default {
        Write-ColorOutput "Unknown command: $Command" $Red
        Write-ColorOutput ""
        Show-Help
    }
} 