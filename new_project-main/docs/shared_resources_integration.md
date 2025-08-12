# Shared Resources Integration

## Overview

The Firebase service has been updated to work with the `shared_resources/Customer_appointment` structure instead of maintaining separate customer appointment collections. This ensures data consistency and follows the Firebase database structure shown in the screenshots.

## Database Structure

The new structure follows this pattern:
```
shared_resources/
├── Customer_appointment/
│   └── {customerId}/
│       └── {orderId}/
│           ├── appointmentId: "0GKR96Y3"
│           ├── appointmentType: "slot"
│           ├── category: "HVAC"
│           ├── createdAt: "August 8, 2025 at 11:25:13 AM UTC+5:30"
│           ├── customerName: "John D.Clover"
│           ├── destinationStatus: "pending"
│           ├── distanceFee: 0
│           ├── id: "0GKR96Y3"
│           ├── jobStatus: "pending"
│           ├── latitude: 13.03925
│           ├── longitude: 80.0430028
│           └── moreWorkDone: {...}
└── alloted_technician/
    └── {technicianId}/
        └── appointment/
            ├── instant/
            ├── slot/
            └── in_progress/
```

## Updated Methods

### 1. updateCustomerAppointmentStatus()
**Path**: `shared_resources/Customer_appointment/{customerId}/{orderId}`

Updates job status and destination status in the customer appointment document.

```dart
await firebaseService.updateCustomerAppointmentStatus(
  customerId,
  orderId,
  'completed',
  additionalData: {
    'reachedAt': DateTime.now().toIso8601String(),
  },
);
```

### 2. updateJobCompletionStatus()
**Path**: `shared_resources/Customer_appointment/{customerId}/{orderId}`

Updates job completion status with optional more work done data.

```dart
await firebaseService.updateJobCompletionStatus(
  customerId,
  orderId,
  'completed',
  moreWorkDoneData,
);
```

### 3. saveWorkCompletionDetails()
**Path**: `shared_resources/Customer_appointment/{customerId}/{orderId}`

Saves additional work completion details in the `moreWorkDone` field.

```dart
await firebaseService.saveWorkCompletionDetails(
  customerId,
  orderId,
  {
    'description': 'Additional repair work',
    'additionalAmount': 150.0,
    'images': ['image1.jpg', 'image2.jpg'],
    'videos': ['repair_video.mp4'],
    'inspectionRequired': true,
    'technicianId': 'technician123',
  },
);
```

### 4. getCustomerAppointmentFromSharedResources()
**Path**: `shared_resources/Customer_appointment/{customerId}/{orderId}`

Retrieves customer appointment data from the shared resources structure.

```dart
final appointmentData = await firebaseService.getCustomerAppointmentFromSharedResources(
  customerId,
  orderId,
);
```

### 5. updateInProgressAppointmentStatus()
**Enhanced to also update customer appointment**

Now accepts optional `customerId` and `orderId` parameters to also update the customer appointment status.

```dart
await firebaseService.updateInProgressAppointmentStatus(
  technicianId,
  appointmentId,
  'completed',
  customerId: customerId,
  orderId: orderId,
);
```

## Updated Screen Integration

### Order Details Screen
- Updated to pass customer ID and order ID when updating appointment status
- Uses the new method signature for `updateCustomerAppointmentStatus()`

### Service Bill Screen
- Updated to use `updateJobCompletionStatus()` for completion
- Passes customer ID and order ID to `updateInProgressAppointmentStatus()`

## Data Flow

1. **Technician accepts appointment**: Updates `alloted_technician` collection
2. **Technician reaches location**: Updates both `alloted_technician` and `Customer_appointment`
3. **Job completion**: Updates both collections with completion status and work details
4. **Additional work**: Stored in `moreWorkDone` field in customer appointment

## Benefits

1. **Single Source of Truth**: Customer appointment data is centralized in shared_resources
2. **Data Consistency**: Both technician and customer views use the same data
3. **Real-time Updates**: Changes are immediately reflected across all interfaces
4. **Scalability**: Structure supports multiple customers and orders efficiently

## Migration Notes

- Old `customer_appointments` collection methods are deprecated
- All new implementations use the `shared_resources` structure
- Existing data remains accessible but new updates go to shared_resources
- Method signatures have been updated to accept `customerId` and `orderId` parameters
