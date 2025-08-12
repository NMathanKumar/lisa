# Pricing Calculation Example

## Overview

The updated Firebase service now properly handles pricing calculations with the following structure:

- **Estimated Price**: Base service fee + parts cost
- **Additional Work Price**: Extra work amount
- **Final Price**: Estimated Price + Additional Work Price

## Example Usage

### 1. Job Completion Without Additional Work

```dart
await firebaseService.updateJobCompletionStatus(
  'customer123',
  'order456',
  'completed',
  estimatedPrice: 150.0, // Service fee (100) + Parts cost (50)
  additionalWorkPrice: 0.0,
);
```

**Result in Firebase:**
```json
{
  "jobStatus": "completed",
  "estimatedPrice": 150.0,
  "additionalWorkPrice": 0.0,
  "finalPrice": 150.0,
  "updatedAt": "2025-01-11T10:30:00Z"
}
```

### 2. Job Completion With Additional Work

```dart
await firebaseService.updateJobCompletionStatus(
  'customer123',
  'order456',
  'completed',
  estimatedPrice: 150.0, // Base estimate
  additionalWorkPrice: 75.0, // Additional work
  moreWorkDoneData: {
    'description': 'Replaced additional pipe section',
    'amount': 75.0,
    'images': ['before.jpg', 'after.jpg'],
    'videos': ['repair_process.mp4'],
    'inspectionRequired': true,
    'submittedAt': '2025-01-11T10:30:00Z',
  },
);
```

**Result in Firebase:**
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

## Status Flow

### 1. Technician Reaches Location
```dart
await firebaseService.updateDestinationStatus(
  'customer123',
  'order456',
  'reached',
  additionalData: {
    'reachedAt': DateTime.now().toIso8601String(),
  },
);
```

**Firebase Update:**
```json
{
  "destinationStatus": "reached",
  "reachedAt": "2025-01-11T09:00:00Z"
}
```

### 2. Job In Progress
```dart
await firebaseService.updateJobStatus(
  'customer123',
  'order456',
  'in_progress',
  additionalData: {
    'startedAt': DateTime.now().toIso8601String(),
  },
);
```

**Firebase Update:**
```json
{
  "jobStatus": "in_progress",
  "startedAt": "2025-01-11T09:15:00Z"
}
```

### 3. Job Completed
```dart
await firebaseService.updateJobCompletionStatus(
  'customer123',
  'order456',
  'completed',
  estimatedPrice: 150.0,
  additionalWorkPrice: 75.0,
  moreWorkDoneData: moreWorkData,
);
```

## Service Bill Screen Integration

The service bill screen now calculates and sends:

1. **Base Total**: `_total` (service fee + parts cost)
2. **Additional Work**: `_additionalAmount` (if more work is done)
3. **Final Price**: Automatically calculated in Firebase service

```dart
await _firebaseService.updateJobCompletionStatus(
  _orderData!['customerId'],
  widget.orderId,
  'completed',
  estimatedPrice: _total, // Base total
  additionalWorkPrice: _moreWorkDone ? _additionalAmount : 0.0,
  moreWorkDoneData: _moreWorkDone && _additionalAmount > 0 ? completionData['additionalWork'] : null,
);
```

## Database Structure Result

```
shared_resources/
└── Customer_appointment/
    └── {customerId}/
        └── {orderId}/
            ├── appointmentId: "0GKR96Y3"
            ├── appointmentType: "slot"
            ├── category: "HVAC"
            ├── customerName: "John D.Clover"
            ├── destinationStatus: "reached"
            ├── jobStatus: "completed"
            ├── estimatedPrice: 150.0
            ├── additionalWorkPrice: 75.0
            ├── finalPrice: 225.0
            ├── moreWorkDone: {
            │   ├── description: "Replaced additional pipe section"
            │   ├── additionalAmount: 75.0
            │   ├── images: ["before.jpg", "after.jpg"]
            │   ├── videos: ["repair_process.mp4"]
            │   ├── inspectionRequired: true
            │   ├── technicianId: "tech123"
            │   ├── submittedAt: "2025-01-11T10:30:00Z"
            │   └── updatedAt: "2025-01-11T10:30:00Z"
            │   }
            ├── reachedAt: "2025-01-11T09:00:00Z"
            ├── startedAt: "2025-01-11T09:15:00Z"
            ├── completedAt: "2025-01-11T10:30:00Z"
            └── updatedAt: "2025-01-11T10:30:00Z"
```

This structure provides complete tracking of the job lifecycle with proper pricing calculations and detailed work documentation.
