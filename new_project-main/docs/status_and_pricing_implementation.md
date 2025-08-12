# Status and Pricing Implementation

## Overview

The Firebase service has been completely updated to handle proper status management and pricing calculations as requested:

1. **Destination Status**: Separate tracking for technician location status
2. **Job Status**: Independent tracking for work progress
3. **More Work Done**: Complete handling with images, videos, description, and pricing
4. **Final Price Calculation**: Automatic calculation of estimated + additional work prices

## Status Management

### 1. Destination Status Updates
When technician reaches the location:

```dart
await firebaseService.updateDestinationStatus(
  customerId,
  orderId,
  'reached',
  additionalData: {
    'reachedAt': DateTime.now().toIso8601String(),
  },
);
```

**Firebase Result:**
```json
{
  "destinationStatus": "reached",
  "reachedAt": "2025-01-11T09:00:00Z",
  "updatedAt": "2025-01-11T09:00:00Z"
}
```

### 2. Job Status Updates
For work progress tracking:

```dart
// Start work
await firebaseService.updateJobStatus(
  customerId,
  orderId,
  'in_progress',
  additionalData: {
    'startedAt': DateTime.now().toIso8601String(),
  },
);

// Complete work
await firebaseService.updateJobStatus(
  customerId,
  orderId,
  'completed',
  additionalData: {
    'completedAt': DateTime.now().toIso8601String(),
  },
);
```

## Pricing Implementation

### 1. Job Completion with Pricing
The service now automatically calculates final price:

```dart
await firebaseService.updateJobCompletionStatus(
  customerId,
  orderId,
  'completed',
  estimatedPrice: 150.0,        // Base service + parts
  additionalWorkPrice: 75.0,    // Additional work amount
  moreWorkDoneData: {
    'description': 'Replaced additional pipe section',
    'amount': 75.0,
    'images': ['before.jpg', 'after.jpg'],
    'videos': ['repair_process.mp4'],
    'inspectionRequired': true,
  },
);
```

**Firebase Result:**
```json
{
  "jobStatus": "completed",
  "estimatedPrice": 150.0,
  "additionalWorkPrice": 75.0,
  "finalPrice": 225.0,
  "moreWorkDone": {
    "description": "Replaced additional pipe section",
    "additionalAmount": 75.0,
    "images": ["before.jpg", "after.jpg"],
    "videos": ["repair_process.mp4"],
    "inspectionRequired": true,
    "technicianId": "tech123",
    "submittedAt": "2025-01-11T10:30:00Z",
    "updatedAt": "2025-01-11T10:30:00Z"
  },
  "updatedAt": "2025-01-11T10:30:00Z"
}
```

### 2. More Work Done Details
Complete tracking of additional work:

```dart
await firebaseService.saveWorkCompletionDetails(
  customerId,
  orderId,
  {
    'description': 'Additional repair work completed',
    'additionalAmount': 75.0,
    'images': ['before.jpg', 'after.jpg'],
    'videos': ['repair_video.mp4'],
    'inspectionRequired': true,
    'technicianId': 'tech123',
    'submittedAt': DateTime.now().toIso8601String(),
  },
);
```

## Updated Screen Integration

### Order Details Screen
- Uses `updateDestinationStatus()` when technician reaches location
- Updates only destination status, not job status
- Properly tracks arrival time

### Service Bill Screen
- Uses `updateJobCompletionStatus()` with full pricing calculation
- Automatically calculates final price (estimated + additional)
- Saves complete more work done details with media files

## Complete Status Flow Example

```dart
// 1. Technician reaches location
await firebaseService.updateDestinationStatus(
  'customer123', 'order456', 'reached',
  additionalData: {'reachedAt': DateTime.now().toIso8601String()}
);

// 2. Start working
await firebaseService.updateJobStatus(
  'customer123', 'order456', 'in_progress',
  additionalData: {'startedAt': DateTime.now().toIso8601String()}
);

// 3. Complete job with pricing
await firebaseService.updateJobCompletionStatus(
  'customer123', 'order456', 'completed',
  estimatedPrice: 150.0,
  additionalWorkPrice: 75.0,
  moreWorkDoneData: moreWorkData,
);
```

## Final Database Structure

```
shared_resources/
└── Customer_appointment/
    └── customer123/
        └── order456/
            ├── appointmentId: "0GKR96Y3"
            ├── appointmentType: "slot"
            ├── category: "HVAC"
            ├── customerName: "John D.Clover"
            ├── destinationStatus: "reached"      // Separate tracking
            ├── jobStatus: "completed"            // Independent tracking
            ├── estimatedPrice: 150.0             // Base price
            ├── additionalWorkPrice: 75.0         // Additional work
            ├── finalPrice: 225.0                 // Auto-calculated
            ├── moreWorkDone: {                   // Complete details
            │   ├── description: "Additional work"
            │   ├── additionalAmount: 75.0
            │   ├── images: ["img1.jpg", "img2.jpg"]
            │   ├── videos: ["video1.mp4"]
            │   ├── inspectionRequired: true
            │   ├── technicianId: "tech123"
            │   └── submittedAt: "2025-01-11T10:30:00Z"
            │   }
            ├── reachedAt: "2025-01-11T09:00:00Z"
            ├── startedAt: "2025-01-11T09:15:00Z"
            ├── completedAt: "2025-01-11T10:30:00Z"
            └── updatedAt: "2025-01-11T10:30:00Z"
```

## Key Benefits

1. **Separate Status Tracking**: Destination and job status are tracked independently
2. **Automatic Price Calculation**: Final price = estimated + additional work
3. **Complete Media Support**: Images and videos for more work done
4. **Detailed Work Documentation**: Full description and inspection requirements
5. **Proper Timestamps**: All status changes are timestamped
6. **Single Source of Truth**: All data in shared_resources structure
