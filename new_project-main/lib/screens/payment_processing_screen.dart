import 'package:flutter/material.dart';
import 'dart:async';
import '../services/firebase_service.dart';
import 'payment_successful_screen.dart';

class PaymentProcessingScreen extends StatefulWidget {
  final String orderId;
  final String customerId;
  final double totalAmount;
  final Map<String, dynamic> orderData;

  const PaymentProcessingScreen({
    super.key,
    required this.orderId,
    required this.customerId,
    required this.totalAmount,
    required this.orderData,
  });

  @override
  State<PaymentProcessingScreen> createState() => _PaymentProcessingScreenState();
}

class _PaymentProcessingScreenState extends State<PaymentProcessingScreen>
    with TickerProviderStateMixin {
  final FirebaseService _firebaseService = FirebaseService();
  late AnimationController _animationController;
  late Animation<double> _animation;
  Timer? _paymentStatusTimer;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _setupAnimation();
    _startPaymentStatusMonitoring();
  }

  void _setupAnimation() {
    _animationController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
    _animationController.repeat();
  }

  void _startPaymentStatusMonitoring() {
    // Check payment status every 3 seconds
    _paymentStatusTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (!_isDisposed) {
        _checkPaymentStatus();
      }
    });
  }

  Future<void> _checkPaymentStatus() async {
    try {
      final paymentStatus = await _firebaseService.getPaymentStatus(
        widget.customerId,
        widget.orderId,
      );

      if (!_isDisposed && paymentStatus == true) {
        _paymentStatusTimer?.cancel();
        _animationController.stop();
        
        // Navigate to payment successful screen
        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => PaymentSuccessfulScreen(
                orderId: widget.orderId,
                customerId: widget.customerId,
                totalAmount: widget.totalAmount,
                orderData: widget.orderData,
              ),
            ),
          );
        }
      }
    } catch (e) {
      print('Error checking payment status: $e');
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _paymentStatusTimer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFF4DD0E1),
        elevation: 0,
        title: const Text(
          'Thozhan',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Service Details Header
              const Text(
                'Service Details',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Estimated Fee Section
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Estimated Fee',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildFeeRow('Service Fee', '\$${widget.orderData['serviceFee']?.toStringAsFixed(2) ?? '0.00'}'),
                    _buildFeeRow('Parts Cost', '\$${widget.orderData['partsCost']?.toStringAsFixed(2) ?? '0.00'}'),
                    const Divider(height: 24),
                    _buildFeeRow('Total', '\$${widget.totalAmount.toStringAsFixed(2)}', isTotal: true),
                  ],
                ),
              ),
              
              const SizedBox(height: 32),
              
              // Payment Processing Section
              Container(
                width: double.infinity,
                height: 400,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Animated Loading Indicator
                    AnimatedBuilder(
                      animation: _animation,
                      builder: (context, child) {
                        return Transform.rotate(
                          angle: _animation.value * 2 * 3.14159,
                          child: Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  const Color(0xFF4DD0E1),
                                  const Color(0xFF4DD0E1).withOpacity(0.3),
                                ],
                                stops: const [0.0, 1.0],
                              ),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.payment,
                                color: Colors.white,
                                size: 40,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    
                    const SizedBox(height: 32),
                    
                    const Text(
                      'Payment Processing...',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    Text(
                      'Please wait while we process your payment',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey[600],
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeeRow(String label, String value, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 16,
              color: isTotal ? Colors.black87 : Colors.grey,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              color: Colors.black87,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
