import 'package:flutter/material.dart';
import '../dashboard_screen.dart';
import '../services/firebase_service.dart';

class CompletedSRDetailsPopup extends StatefulWidget {
  final AppointmentModel appointment;

  const CompletedSRDetailsPopup({
    super.key,
    required this.appointment,
  });

  @override
  State<CompletedSRDetailsPopup> createState() => _CompletedSRDetailsPopupState();
}

class _CompletedSRDetailsPopupState extends State<CompletedSRDetailsPopup> {
  final FirebaseService _firebaseService = FirebaseService();
  Map<String, dynamic>? _moreWorkDetails;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMoreWorkDetails();
  }

  Future<void> _loadMoreWorkDetails() async {
    try {
      setState(() {
        _isLoading = true;
      });

      // Get more work details from Firebase
      final moreWorkDetails = await _firebaseService.getMoreWorkDetails(
        widget.appointment.customerId,
        widget.appointment.id,
      );

      setState(() {
        _moreWorkDetails = moreWorkDetails;
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading more work details: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 600),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.green.shade100,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.green),
                      ),
                      child: const Text(
                        'COMPLETED',
                        style: TextStyle(
                          color: Colors.green,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: widget.appointment.type == 'instant' 
                            ? Colors.orange.shade100 
                            : Colors.blue.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        widget.appointment.type.toUpperCase(),
                        style: TextStyle(
                          color: widget.appointment.type == 'instant' 
                              ? Colors.orange.shade700 
                              : Colors.blue.shade700,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                
                const SizedBox(height: 16),
                
                // Service Title
                Text(
                  widget.appointment.service,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                
                const SizedBox(height: 16),
                
                // Customer Details
                _buildDetailRow(
                  icon: Icons.person,
                  label: 'Customer',
                  value: widget.appointment.customerName,
                ),
                
                const SizedBox(height: 12),
                
                // Location
                _buildDetailRow(
                  icon: Icons.location_on,
                  label: 'Location',
                  value: widget.appointment.location ?? 'Not specified',
                ),
                
                const SizedBox(height: 12),
                
                // Date & Time
                _buildDetailRow(
                  icon: Icons.calendar_today,
                  label: 'Date & Time',
                  value: '${widget.appointment.date} at ${widget.appointment.time}',
                ),
                
                const SizedBox(height: 16),
                
                // Services Section
                const Text(
                  'Services Provided',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                
                const SizedBox(height: 8),
                
                // Services List
                ...widget.appointment.services.map((service) => 
                  _buildServiceItem(service)
                ).toList(),
                
                const SizedBox(height: 16),
                
                // Pricing Section
                const Text(
                  'Pricing Details',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                
                const SizedBox(height: 8),
                
                // Estimated Price
                _buildPriceRow(
                  'Estimated Price',
                  _calculateEstimatedPrice(),
                  isEstimated: true,
                ),
                
                // More Work (if any)
                if (_moreWorkDetails != null && _moreWorkDetails!['moreWorkPrice'] != null)
                  _buildPriceRow(
                    'Additional Work',
                    _moreWorkDetails!['moreWorkPrice'].toDouble(),
                    isAdditional: true,
                  ),
                
                const Divider(thickness: 1),
                
                // Total Price
                _buildPriceRow(
                  'Total Amount',
                  _calculateTotalPrice(),
                  isTotal: true,
                ),
                
                // More Work Details (if any)
                if (_moreWorkDetails != null && _moreWorkDetails!['moreWorkDescription'] != null) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Additional Work Details',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _moreWorkDetails!['moreWorkDescription'],
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ],
                
                const SizedBox(height: 20),
                
                // Action Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4DD0E1),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Close',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildServiceItem(Map<String, dynamic> service) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  service['name'] ?? 'Service',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (service['description'] != null)
                  Text(
                    service['description'],
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            '₹${(service['totalPrice'] ?? 0).toStringAsFixed(2)}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Color(0xFF4DD0E1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceRow(String label, double amount, {
    bool isEstimated = false,
    bool isAdditional = false,
    bool isTotal = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isTotal ? 16 : 14,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.w500,
              color: isTotal ? Colors.black87 : Colors.grey.shade700,
            ),
          ),
          Text(
            '₹${amount.toStringAsFixed(2)}',
            style: TextStyle(
              fontSize: isTotal ? 16 : 14,
              fontWeight: FontWeight.bold,
              color: isTotal 
                  ? const Color(0xFF4DD0E1)
                  : isAdditional 
                      ? Colors.orange.shade700
                      : Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }

  double _calculateEstimatedPrice() {
    return widget.appointment.services.fold(0.0, (sum, service) {
      return sum + (service['totalPrice'] ?? 0).toDouble();
    });
  }

  double _calculateTotalPrice() {
    double estimatedPrice = _calculateEstimatedPrice();
    double moreWorkPrice = _moreWorkDetails?['moreWorkPrice']?.toDouble() ?? 0.0;
    return estimatedPrice + moreWorkPrice;
  }
}
