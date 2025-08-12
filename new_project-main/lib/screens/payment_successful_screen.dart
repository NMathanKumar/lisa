import 'package:flutter/material.dart';
import '../services/firebase_service.dart';
import '../dashboard_screen.dart';

class PaymentSuccessfulScreen extends StatefulWidget {
  final String orderId;
  final String customerId;
  final double totalAmount;
  final Map<String, dynamic> orderData;

  const PaymentSuccessfulScreen({
    super.key,
    required this.orderId,
    required this.customerId,
    required this.totalAmount,
    required this.orderData,
  });

  @override
  State<PaymentSuccessfulScreen> createState() => _PaymentSuccessfulScreenState();
}

class _PaymentSuccessfulScreenState extends State<PaymentSuccessfulScreen>
    with TickerProviderStateMixin {
  final FirebaseService _firebaseService = FirebaseService();
  late AnimationController _checkAnimationController;
  late Animation<double> _checkAnimation;
  late AnimationController _confettiAnimationController;
  late Animation<double> _confettiAnimation;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _moveJobToHistory();
  }

  void _setupAnimations() {
    // Check mark animation
    _checkAnimationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _checkAnimation = CurvedAnimation(
      parent: _checkAnimationController,
      curve: Curves.elasticOut,
    );

    // Confetti animation
    _confettiAnimationController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _confettiAnimation = CurvedAnimation(
      parent: _confettiAnimationController,
      curve: Curves.easeOut,
    );

    // Start animations
    _checkAnimationController.forward();
    _confettiAnimationController.forward();
  }

  Future<void> _moveJobToHistory() async {
    try {
      // Move the completed job to history
      await _firebaseService.moveJobToHistory(
        widget.customerId,
        widget.orderId,
        widget.orderData,
      );
    } catch (e) {
      print('Error moving job to history: $e');
    }
  }

  void _goToHome() {
    // Navigate to dashboard and clear all previous routes
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (context) => const DashboardScreen(),
      ),
      (route) => false,
    );
  }

  @override
  void dispose() {
    _checkAnimationController.dispose();
    _confettiAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Thozhan',
          style: TextStyle(
            color: Color(0xFF4DD0E1),
            fontSize: 24,
            fontWeight: FontWeight.bold,
            fontStyle: FontStyle.italic,
          ),
        ),
        centerTitle: true,
        leading: Container(
          margin: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(12),
          ),
          child: IconButton(
            icon: const Icon(Icons.person, color: Colors.grey),
            onPressed: () {},
          ),
        ),
        automaticallyImplyLeading: false,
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
                    _buildFeeRow('Service Fee', '\$${(widget.orderData['serviceFee'] ?? 150.0).toStringAsFixed(2)}'),
                    _buildFeeRow('Parts Cost', '\$${(widget.orderData['partsCost'] ?? 75.0).toStringAsFixed(2)}'),
                    const Divider(height: 24),
                    _buildFeeRow('Total', '\$${widget.totalAmount.toStringAsFixed(2)}', isTotal: true),
                  ],
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Additional work note
              const Text(
                'If you done more than given',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey,
                ),
              ),
              
              const SizedBox(height: 32),
              
              // Payment Successful Section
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
                child: Stack(
                  children: [
                    // Confetti background
                    AnimatedBuilder(
                      animation: _confettiAnimation,
                      builder: (context, child) {
                        return Positioned.fill(
                          child: CustomPaint(
                            painter: ConfettiPainter(_confettiAnimation.value),
                          ),
                        );
                      },
                    ),
                    
                    // Main content
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Animated Success Icon
                        AnimatedBuilder(
                          animation: _checkAnimation,
                          builder: (context, child) {
                            return Transform.scale(
                              scale: _checkAnimation.value,
                              child: Container(
                                width: 100,
                                height: 100,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.orange.withOpacity(0.1),
                                  border: Border.all(
                                    color: Colors.orange,
                                    width: 3,
                                  ),
                                ),
                                child: const Center(
                                  child: Icon(
                                    Icons.check,
                                    color: Colors.orange,
                                    size: 50,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        
                        const SizedBox(height: 32),
                        
                        const Text(
                          'Payment Successful',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        
                        const SizedBox(height: 16),
                        
                        Text(
                          'Your payment has been processed successfully',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 32),
              
              // Go To Home Button
              Container(
                width: double.infinity,
                height: 60,
                decoration: BoxDecoration(
                  color: const Color(0xFFE53E3E),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _goToHome,
                    borderRadius: BorderRadius.circular(16),
                    child: const Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Go To Home',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(
                            Icons.arrow_forward,
                            color: Colors.white,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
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

// Custom painter for confetti animation
class ConfettiPainter extends CustomPainter {
  final double animationValue;

  ConfettiPainter(this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    
    // Draw confetti particles
    final particles = [
      {'color': Colors.orange, 'x': 0.2, 'y': 0.3},
      {'color': Colors.purple, 'x': 0.8, 'y': 0.2},
      {'color': Colors.pink, 'x': 0.1, 'y': 0.6},
      {'color': Colors.yellow, 'x': 0.9, 'y': 0.7},
      {'color': Colors.blue, 'x': 0.3, 'y': 0.8},
      {'color': Colors.green, 'x': 0.7, 'y': 0.4},
    ];

    for (var particle in particles) {
      paint.color = (particle['color'] as Color).withOpacity(animationValue * 0.7);
      
      final x = (particle['x'] as double) * size.width;
      final y = (particle['y'] as double) * size.height;
      
      // Draw different shapes
      if (particles.indexOf(particle) % 3 == 0) {
        // Circle
        canvas.drawCircle(Offset(x, y), 4 * animationValue, paint);
      } else if (particles.indexOf(particle) % 3 == 1) {
        // Star
        _drawStar(canvas, paint, Offset(x, y), 6 * animationValue);
      } else {
        // Plus
        _drawPlus(canvas, paint, Offset(x, y), 6 * animationValue);
      }
    }
  }

  void _drawStar(Canvas canvas, Paint paint, Offset center, double size) {
    final path = Path();
    final angle = 2 * 3.14159 / 5;
    
    for (int i = 0; i < 5; i++) {
      final x = center.dx + size * (i % 2 == 0 ? 1 : 0.5) * 
          (i == 0 ? 1 : (i == 1 ? 0.309 : (i == 2 ? -0.809 : (i == 3 ? -0.809 : 0.309))));
      final y = center.dy + size * (i % 2 == 0 ? 1 : 0.5) * 
          (i == 0 ? 0 : (i == 1 ? 0.951 : (i == 2 ? 0.588 : (i == 3 ? -0.588 : -0.951))));
      
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  void _drawPlus(Canvas canvas, Paint paint, Offset center, double size) {
    final rect1 = Rect.fromCenter(center: center, width: size, height: size / 3);
    final rect2 = Rect.fromCenter(center: center, width: size / 3, height: size);
    canvas.drawRect(rect1, paint);
    canvas.drawRect(rect2, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
