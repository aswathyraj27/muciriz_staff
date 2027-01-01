import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
import 'models/order.dart';
import 'models/shop_product.dart';
import 'models/misc_purchase.dart';
import 'models/product_submission.dart';
import 'models/user_profile.dart';
import 'services/api_service.dart';

import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/orders_list_screen.dart';
import 'screens/order_detail_screen.dart';
import 'screens/shop_sale_screen.dart';
import 'screens/sale_confirmation_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/misc_purchases_screen.dart';
import 'screens/add_product_screen.dart';
import 'screens/offline_screen.dart';
import 'screens/access_denied_screen.dart';
import 'screens/register_order_screen.dart';
import 'screens/inventory_screen.dart';
import 'screens/menu_screen.dart';
import 'widgets/bottom_nav_bar.dart';
import 'package:geolocator/geolocator.dart';

import 'dart:async';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('Starting Muciriz Staff App...');
  try {
    debugPrint('Initializing Firebase...');
    await Firebase.initializeApp();
    debugPrint('Firebase initialized successfully.');

    // Register top-level background message handler before runApp
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Initialize notification service and channels
    await NotificationService().initialize();
  } catch (e) {
    debugPrint('Firebase/FCM failed to initialize: $e');
  }
  debugPrint('Calling runApp(MucirizStaffApp)...');
  runApp(const MucirizStaffApp());
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class MucirizStaffApp extends StatelessWidget {
  const MucirizStaffApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Muciriz Staff Portal',
      theme: AppTheme.lightTheme,
      debugShowCheckedModeBanner: false,
      home: const MainNavigationWrapper(),
    );
  }
}

class MainNavigationWrapper extends StatefulWidget {
  const MainNavigationWrapper({Key? key}) : super(key: key);

  @override
  State<MainNavigationWrapper> createState() => _MainNavigationWrapperState();
}

class _MainNavigationWrapperState extends State<MainNavigationWrapper> with WidgetsBindingObserver {
  final ApiService apiService = ApiService();
  bool _isLoading = true;
  bool _isAuthenticated = false;
  String _currentScreen = 'login';
  String _activeTab = 'menu';
  String _registerOrderBackScreen = 'menu';
  bool _isPunchedIn = false;
  bool _isCheckingPunchStatus = true;
  bool _isSubmittingPunch = false;

  // State
  List<OrderModel> _orders = [];
  List<ShopProductModel> _shopProducts = [];
  List<MiscPurchaseModel> _miscPurchases = [];
  List<ProductSubmissionModel> _productSubmissions = [];
  late UserProfileModel _userProfile;

  List<Map<String, dynamic>> _locations = [];
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _brands = [];
  String? _activeLocationId;

  OrderModel? _selectedOrder;
  Timer? _pollingTimer;
  final TextEditingController _alarmCommentController = TextEditingController();
  String? _lastAlarmOrderId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _userProfile = UserProfileModel(
      name: 'Loading...',
      phone: '',
      role: '',
      avatar: 'https://lh3.googleusercontent.com/aida-public/AB6AXuB0XLDSX7JhXs9-7j0-QGGurLa7igMON7HD2NwOlLVEDC2MqvV_ECN1cxu9YKmyZYjVoWW2sZFepJDOP8wK5mYlg2iwh8hR36ca_pUXzp6e62h1KXDbIvMfKsim7E9XWpA2-l5VvyKPftT0IX0pfwB24pJ4lcJJA7hey3p5rZLF7ZRwcEV_ynztYrgyNHn6QxPgx4hgHRPKcOsc3YIXt79EQxo-X6m2RkF9AlmrKVydVqdaEgTiES5Bw_Wi2Hw2gSooQFKfPe80_aem',
      assignedLocations: [],
      permissions: [],
    );
    NotificationService.navigationTarget.addListener(_handleNotificationNavigation);
    _initApp();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _alarmCommentController.dispose();
    _stopPolling();
    NotificationService.navigationTarget.removeListener(_handleNotificationNavigation);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      NotificationService().checkPendingAlarm();
      if (_isAuthenticated) {
        debugPrint('App resumed: refreshing device token registration and polling orders...');
        NotificationService().registerDeviceToken();
        _checkForNewOrders();
        _checkPunchStatus();
      }
    }
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 30), (timer) async {
      if (!_isAuthenticated) return;
      await _checkForNewOrders();
    });
  }

  void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  Future<void> _checkForNewOrders() async {
    if (!apiService.isAuthenticated) return;
    try {
      final orders = await apiService.getOrders();
      final products = await apiService.getProducts();
      final purchases = await apiService.getMiscPurchases();

      // Check if we have new pending orders that weren't in the list
      final oldPendingIds = _orders
          .where((o) => o.status == OrderStatus.pending)
          .map((o) => o.id)
          .toSet();

      final newPendingOrders = orders
          .where((o) => o.status == OrderStatus.pending && !oldPendingIds.contains(o.id))
          .toList();

      setState(() {
        _orders = orders;
        _shopProducts = products;
        _miscPurchases = purchases;
      });

      if (newPendingOrders.isNotEmpty) {
        // Trigger the alarm overlay and ringtone for the first new pending order
        final newOrder = newPendingOrders.first;
        NotificationService.activeAlarm.value = {
          'orderId': newOrder.id,
          'step': '0',
        };
        debugPrint('Local polling detected new pending order: ${newOrder.id}. Triggering alarm.');
      }
    } catch (e) {
      debugPrint('Failed to poll for new orders: $e');
      if (e.toString().contains('401') || e.toString().toLowerCase().contains('unauthorized')) {
        _onLogout();
      }
    }
  }

  void _handleNotificationNavigation() {
    if (!_isPunchedIn) return;
    final target = NotificationService.navigationTarget.value;
    if (target == null) return;

    final screen = target['screen'];
    final id = target['id'];

    if (screen == '/order_details' || screen == 'order-detail' || screen == '/orders') {
      if (id != null && id.isNotEmpty) {
        final matched = _orders.firstWhere(
          (o) => o.id == id,
          orElse: () => OrderModel(
            id: id,
            orderNumber: '',
            customerName: '',
            phone: '',
            addressLine1: '',
            addressLine2: '',
            status: OrderStatus.pending,
            dateSlot: '',
            paymentMethod: '',
            items: [],
            timeline: [],
            subtotal: 0.0,
            gstAmount: 0.0,
            totalAmount: 0.0,
            discountAmount: 0.0,
          ),
        );
        setState(() {
          _selectedOrder = matched;
          _currentScreen = 'order-detail';
        });
      } else {
        setState(() {
          _currentScreen = 'orders';
          _activeTab = 'orders';
        });
      }
    } else if (screen == '/profile' || screen == 'profile') {
      setState(() {
        _currentScreen = 'profile';
        _activeTab = 'profile';
      });
    } else if (screen == '/settings' || screen == 'settings') {
      setState(() {
        _currentScreen = 'settings';
        _activeTab = 'settings';
      });
    }
  }

  Future<void> _initApp() async {
    await apiService.init();
    if (apiService.isAuthenticated) {
      setState(() {
        _isAuthenticated = true;
        _userProfile = apiService.userProfile!;
        _currentScreen = 'orders';
        _activeTab = 'orders';
        _isCheckingPunchStatus = true;
      });
      NotificationService().registerDeviceToken();
      await _loadInitialData();
      _startPolling();
      await _checkPunchStatus();
    } else {
      setState(() {
        _isAuthenticated = false;
        _currentScreen = 'login';
        _isCheckingPunchStatus = false;
      });
    }
  }

  Future<void> _loadInitialData() async {
    try {
      final locs = await apiService.getLocations();
      final cats = await apiService.getCategories();
      final brnds = await apiService.getBrands();
      
      setState(() {
        _locations = locs;
        _categories = cats;
        _brands = brnds;
        if (locs.isNotEmpty && _activeLocationId == null) {
          _activeLocationId = locs.first['id']?.toString();
        }
      });

      await _reloadData();
    } catch (e) {
      debugPrint('Failed to load metadata: $e');
    }
  }

  Future<void> _reloadData() async {
    if (!apiService.isAuthenticated) return;
    try {
      final orders = await apiService.getOrders();
      final products = await apiService.getProducts();
      final purchases = await apiService.getMiscPurchases();

      setState(() {
        _orders = orders;
        _shopProducts = products;
        _miscPurchases = purchases;
      });
    } catch (e) {
      debugPrint('Failed to reload data: $e');
    }
  }

  void _onFinishSplash() {
    setState(() {
      _isLoading = false;
    });
  }

  void _onLoginSuccess() async {
    setState(() {
      _isAuthenticated = true;
      _currentScreen = 'orders';
      _activeTab = 'orders';
      _isCheckingPunchStatus = true;
    });
    NotificationService().registerDeviceToken();
    _startPolling();
    await _checkPunchStatus();
  }

  Future<void> _checkPunchStatus() async {
    try {
      final logs = await apiService.getMyAttendanceLogs();
      bool isPunchedIn = false;
      if (logs.isNotEmpty) {
        final latest = logs.first;
        final actionType = latest['actionType']?.toString();
        if (actionType == 'PunchIn' || actionType == 'BreakEnd') {
          isPunchedIn = true;
        }
      }
      setState(() {
        _isPunchedIn = isPunchedIn;
        _isCheckingPunchStatus = false;
      });
    } catch (e) {
      debugPrint('Failed to check punch status: $e');
      if (e.toString().contains('401') || e.toString().toLowerCase().contains('unauthorized')) {
        _onLogout();
        return;
      }
      setState(() {
        _isCheckingPunchStatus = false;
      });
    }
  }

  Future<Position?> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location services are disabled. Please enable location services to punch.')),
      );
      return null;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (!mounted) return null;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permissions are denied.')),
        );
        return null;
      }
    }
    
    if (permission == LocationPermission.deniedForever) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location permissions are permanently denied. Please grant location permissions in settings.')),
      );
      return null;
    } 

    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );
  }

  Future<void> _handleOverlayPunchIn() async {
    setState(() => _isSubmittingPunch = true);
    try {
      Position? position;
      try {
        position = await _getCurrentLocation();
      } catch (e) {
        debugPrint("Error getting location: $e");
      }

      await apiService.logAttendance(
        actionType: 'PunchIn',
        latitude: position?.latitude.toString(),
        longitude: position?.longitude.toString(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Successfully logged Punch In!'),
          backgroundColor: Color(0xFF00626A),
        ),
      );

      setState(() {
        _isPunchedIn = true;
        _isSubmittingPunch = false;
        _currentScreen = 'orders';
        _activeTab = 'orders';
      });
    } catch (e) {
      if (!mounted) return;
      final errStr = e.toString();
      if (errStr.contains('401') || errStr.toLowerCase().contains('unauthorized') || errStr.toLowerCase().contains('authentication')) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Session expired or unauthorized for local backend. Please log in again.'),
            backgroundColor: AppTheme.errorRed,
          ),
        );
        _onLogout();
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to log attendance: $e'),
          backgroundColor: AppTheme.errorRed,
        ),
      );
      setState(() => _isSubmittingPunch = false);
    }
  }

  Widget _buildPunchInOverlay(BuildContext parentContext) {
    return Positioned.fill(
      child: Material(
        color: Colors.black.withValues(alpha: 0.7),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: SafeArea(
            child: Center(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 32),
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 15,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        color: Color(0xFFE0F7FA),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.access_time_filled,
                        color: Color(0xFF00626A),
                        size: 56,
                      ),
                    ),
                    const SizedBox(height: 20),
                     const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'ATTENDANCE PUNCH IN',
                        maxLines: 1,
                        style: TextStyle(
                          color: Color(0xFF00626A),
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'You are currently punched out.\nPlease punch in to start your shift and access orders, inventory, and menu.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey[700],
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 32),
                    if (_isSubmittingPunch)
                      const CircularProgressIndicator(color: Color(0xFF00626A))
                    else
                      Column(
                        children: [
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF00626A),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 2,
                              ),
                              onPressed: _handleOverlayPunchIn,
                              icon: const Icon(Icons.login),
                              label: const Text(
                                'PUNCH IN NOW',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextButton.icon(
                            onPressed: _onLogout,
                            icon: const Icon(Icons.logout, color: AppTheme.errorRed, size: 18),
                            label: const Text(
                              'Logout',
                              style: TextStyle(
                                color: AppTheme.errorRed,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _onLogout() async {
    _stopPolling();
    NotificationService().stopAlarm();
    await apiService.logout();
    setState(() {
      _isAuthenticated = false;
      _currentScreen = 'login';
    });
  }

  void _handleTabSelect(String tab) {
    if (!_isPunchedIn && tab != 'profile') return;
    setState(() {
      _activeTab = tab;
      _currentScreen = tab;
    });
  }

  void _handleUpdateOrderStatus(
    OrderModel order,
    OrderStatus newStatus, {
    String? paymentMethod,
    String? comment,
    String? provisionStatus,
  }) async {
    try {
      if (newStatus == OrderStatus.cancelled) {
        final reason = (comment != null && comment.trim().isNotEmpty)
            ? comment.trim()
            : 'Rejected by staff';
        await apiService.staffCancelOrder(
          order.id,
          reason: reason,
          comment: reason,
        );
      } else {
        await apiService.updateOrderState(
          order.id,
          newStatus.backendString,
          comment: comment,
          provisionStatus: provisionStatus,
        );
      }
      setState(() {
        order.status = newStatus;
      });
      if (newStatus == OrderStatus.completed || newStatus == OrderStatus.delivered) {
        await apiService.confirmOrderPayment(order.id, paymentMethod ?? order.paymentMethod);
      }
      await _reloadData();
    } catch (e) {
      debugPrint('Failed to update order status: $e');
      rethrow;
    }
  }

  Future<bool> _handleLogin(String phone, String password) async {
    try {
      final profile = await apiService.login(phone, password);
      setState(() {
        _userProfile = profile;
      });
      await _loadInitialData();
      NotificationService().registerDeviceToken();
      _startPolling();
      return true;
    } catch (e) {
      debugPrint('Login failed: $e');
      rethrow;
    }
  }

  Future<void> _handleChangeLocation(String locationId) async {
    setState(() {
      _activeLocationId = locationId;
    });
    await _reloadData();
  }

  Future<bool> _handleConfirmSale(String paymentMethod) async {
    if (_activeLocationId == null) return false;
    
    final cartItems = _shopProducts
        .where((p) => p.cartQty > 0)
        .map((p) => {
              'productId': p.id,
              'quantity': p.cartQty,
            })
        .toList();

    if (cartItems.isEmpty) return false;

    try {
      await apiService.createShopSale(
        items: cartItems,
        paymentMethod: paymentMethod,
        locationId: _activeLocationId!,
      );
      await _reloadData();
      return true;
    } catch (e) {
      debugPrint('Failed to confirm shop sale: $e');
      rethrow;
    }
  }

  Future<bool> _handleAddMiscPurchase({
    required String item,
    required String qty,
    required double cost,
    required String notes,
    required String locationId,
  }) async {
    try {
      await apiService.createMiscPurchase(
        itemName: item,
        quantity: qty,
        cost: cost,
        notes: notes,
        locationId: locationId,
      );
      await _reloadData();
      return true;
    } catch (e) {
      debugPrint('Failed to add misc purchase: $e');
      rethrow;
    }
  }

  Future<bool> _handleAddProductSubmission({
    required String name,
    required String categoryId,
    required String brandId,
    required double price,
    required double basePrice,
    required int grossWeight,
    required int netWeight,
    required bool gstApplicable,
    required int gstPercent,
    required List<String> locationIds,
    required Map<String, int> branchStocks,
    String? localImagePath,
  }) async {
    try {
      await apiService.createProduct(
        name: name,
        categoryId: categoryId,
        brandId: brandId,
        price: price,
        basePrice: basePrice,
        grossWeight: grossWeight,
        netWeight: netWeight,
        gstApplicable: gstApplicable,
        gstPercent: gstPercent,
        locationIds: locationIds,
        branchStocks: branchStocks,
        localImagePath: localImagePath,
      );

      final categoryName = _categories.firstWhere(
        (c) => c['id'] == categoryId,
        orElse: () => {'name': 'Unknown'},
      )['name'] ?? 'Unknown';

      final newSubmission = ProductSubmissionModel(
        id: 'sub${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        category: categoryName,
        grossWeight: grossWeight < 1000 ? '${grossWeight}g' : '${(grossWeight / 1000).toStringAsFixed(1)}kg',
        netWeight: netWeight < 1000 ? '${netWeight}g' : '${(netWeight / 1000).toStringAsFixed(1)}kg',
        price: price,
        gstPercentage: '$gstPercent%',
        enableGst: gstApplicable,
        status: 'Pending Approval',
        image: 'https://images.unsplash.com/photo-1534483509719-3feaee7c30da?w=300&q=80',
        addedTime: 'Just Now',
      );

      setState(() {
        _productSubmissions.insert(0, newSubmission);
      });
      return true;
    } catch (e) {
      debugPrint('Failed to add product: $e');
      rethrow;
    }
  }

  double get _currentCartSubtotal {
    return _shopProducts.fold(0.0, (sum, p) => sum + (p.price * p.cartQty));
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return SplashScreen(onFinishLoading: _onFinishSplash);
    }

    if (!_isAuthenticated) {
      return LoginScreen(
        onLogin: _handleLogin,
        onLoginSuccess: _onLoginSuccess,
        onNavigateScreen: (screen) {
          setState(() {
            _currentScreen = screen;
          });
        },
      );
    }

    Widget bodyContent;

    switch (_currentScreen) {
      case 'orders':
        bodyContent = OrdersListScreen(
          orders: _orders,
          locations: _locations,
          activeLocationId: _activeLocationId,
          currentStaffId: apiService.userProfile?.id,
          onChangeLocation: _handleChangeLocation,
          onSelectOrder: (order) {
            setState(() {
              _selectedOrder = order;
              _currentScreen = 'order-detail';
            });
          },
          onStartShopSale: () => setState(() => _currentScreen = 'shop-sale'),
          onRefresh: _reloadData,
          onBack: () => setState(() {
            _currentScreen = 'menu';
            _activeTab = 'menu';
          }),
        );
        break;

      case 'menu':
        bodyContent = MenuScreen(
          onOpenOrders: () => setState(() => _currentScreen = 'orders'),
          onStartShopSale: () => setState(() => _currentScreen = 'shop-sale'),
          onOpenMiscPurchases: () => setState(() => _currentScreen = 'misc-purchases'),
          onOpenInventory: () => setState(() => _currentScreen = 'inventory'),
          onOpenAddProduct: () => setState(() => _currentScreen = 'add-product'),
          onOpenSettings: () => setState(() => _currentScreen = 'settings'),
        );
        break;

      case 'order-detail':
        bodyContent = OrderDetailScreen(
          order: _selectedOrder ?? (_orders.isNotEmpty ? _orders.first : OrderModel(
            id: '',
            orderNumber: '',
            customerName: '',
            phone: '',
            addressLine1: '',
            addressLine2: '',
            status: OrderStatus.pending,
            dateSlot: '',
            paymentMethod: '',
            items: [],
            timeline: [],
            subtotal: 0.0,
            gstAmount: 0.0,
            totalAmount: 0.0,
            discountAmount: 0.0,
          )),
          onBack: () => setState(() => _currentScreen = 'orders'),
          onUpdateOrderStatus: _handleUpdateOrderStatus,
        );
        break;

      case 'shop-sale':
        bodyContent = ShopSaleScreen(
          products: _shopProducts,
          categories: _categories,
          brands: _brands,
          onBack: () => setState(() => _currentScreen = 'menu'),
          onProceedToCheckout: () {
            setState(() {
              _registerOrderBackScreen = 'shop-sale';
              _currentScreen = 'register-order';
            });
          },
        );
        break;

      case 'sale-confirmation':
        bodyContent = SaleConfirmationScreen(
          subtotal: _currentCartSubtotal,
          onBackToOrders: () {
            setState(() {
              for (var p in _shopProducts) {
                p.cartQty = 0;
              }
              _currentScreen = 'menu';
            });
          },
          onConfirmSale: _handleConfirmSale,
        );
        break;

      case 'profile':
        bodyContent = ProfileScreen(
          userProfile: _userProfile,
          onLogout: _onLogout,
          isPunchedIn: _isPunchedIn,
          onPunchStatusChanged: (isPunchedIn) {
            setState(() {
              _isPunchedIn = isPunchedIn;
              if (!isPunchedIn) {
                _currentScreen = 'orders';
                _activeTab = 'orders';
              }
            });
          },
        );
        break;

      case 'settings':
        bodyContent = SettingsScreen(
          onLogout: _onLogout,
          onBack: () => setState(() {
            _currentScreen = 'menu';
            _activeTab = 'menu';
          }),
        );
        break;

      case 'misc-purchases':
        bodyContent = MiscPurchasesScreen(
          purchases: _miscPurchases,
          locations: _locations,
          apiService: apiService,
          activeLocationId: _activeLocationId,
          onBack: () => setState(() => _currentScreen = 'menu'),
          onAddPurchase: _handleAddMiscPurchase,
        );
        break;

      case 'add-product':
        bodyContent = AddProductScreen(
          submissions: _productSubmissions,
          categories: _categories,
          brands: _brands,
          locations: _locations,
          onBack: () => setState(() => _currentScreen = 'menu'),
          onSubmitProduct: _handleAddProductSubmission,
        );
        break;

      case 'register-order':
        bodyContent = RegisterOrderScreen(
          products: _shopProducts,
          locations: _locations,
          categories: _categories,
          brands: _brands,
          activeLocationId: _activeLocationId,
          onBack: () => setState(() => _currentScreen = _registerOrderBackScreen),
          onOrderCreated: () async {
            await _reloadData();
            setState(() {
              for (var p in _shopProducts) {
                p.cartQty = 0;
              }
              _currentScreen = 'menu';
            });
          },
        );
        break;

      case 'inventory':
        bodyContent = InventoryScreen(
          products: _shopProducts,
          locations: _locations,
          activeLocationId: _activeLocationId,
          onBack: () => setState(() => _currentScreen = 'menu'),
          apiService: apiService,
          onRefreshData: _reloadData,
        );
        break;

      case 'offline':
        bodyContent = OfflineScreen(
          onRetryConnection: () => setState(() => _currentScreen = 'orders'),
        );
        break;

      case 'access-denied':
        bodyContent = AccessDeniedScreen(
          onGoBack: () => setState(() => _currentScreen = 'orders'),
        );
        break;

      default:
        bodyContent = OrdersListScreen(
          orders: _orders,
          locations: _locations,
          activeLocationId: _activeLocationId,
          currentStaffId: apiService.userProfile?.id,
          onChangeLocation: _handleChangeLocation,
          onSelectOrder: (order) {
            NotificationService().stopAlarm();
            setState(() {
              _selectedOrder = order;
              _currentScreen = 'order-detail';
            });
          },
          onStartShopSale: () => setState(() => _currentScreen = 'shop-sale'),
          onRefresh: _reloadData,
        );
    }

    final bool showBottomNav = _isPunchedIn && [
      'menu',
      'profile',
    ].contains(_currentScreen);

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (NotificationService.isAlarmRinging) {
          NotificationService().stopAlarmSound();
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            bodyContent,
            if (_isAuthenticated && !_isCheckingPunchStatus && !_isPunchedIn)
              _buildPunchInOverlay(context),
            ValueListenableBuilder<Map<String, dynamic>?>(
              valueListenable: NotificationService.activeAlarm,
              builder: (context, alarmData, child) {
                if (alarmData == null) return const SizedBox.shrink();
                return _buildAlarmOverlay(context, alarmData);
              },
            ),
          ],
        ),
        bottomNavigationBar: showBottomNav && NotificationService.activeAlarm.value == null
            ? BottomNavBar(
                activeTab: _activeTab,
                onSelectTab: _handleTabSelect,
              )
            : null,
      ),
    );
  }

  Widget _buildAlarmOverlay(BuildContext parentContext, Map<String, dynamic> alarmData) {
    final String orderId = alarmData['orderId'] ?? '';
    final String step = alarmData['step'] ?? '0';
    if (_lastAlarmOrderId != orderId) {
      _lastAlarmOrderId = orderId;
      _alarmCommentController.clear();
    }
    bool isAccepting = false;

    return FutureBuilder<OrderModel>(
      future: apiService.getOrderById(orderId),
      builder: (context, snapshot) {
        final order = snapshot.data;
        final isLoading = snapshot.connectionState == ConnectionState.waiting;
        final hasError = snapshot.hasError;

        return StatefulBuilder(
          builder: (context, setOverlayState) {
            return Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (_) {
                  // Instantly silence sound and vibration as soon as user taps anywhere on screen
                  NotificationService().stopAlarmSound();
                },
                child: Material(
                  color: Colors.black.withValues(alpha: 0.65),
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: SafeArea(
                      child: Center(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.grey[900]?.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: order?.isExpressDelivery == true
                                  ? Colors.amber.withValues(alpha: 0.6)
                                  : Colors.redAccent.withValues(alpha: 0.6),
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: order?.isExpressDelivery == true
                                    ? Colors.amber.withValues(alpha: 0.3)
                                    : Colors.redAccent.withValues(alpha: 0.3),
                                blurRadius: 20,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Stack(
                            children: [
                              Positioned(
                                top: 0,
                                right: 0,
                                child: IconButton(
                                  icon: const Icon(Icons.close, color: Colors.white70),
                                  onPressed: () {
                                    NotificationService().stopAlarm();
                                  },
                                ),
                              ),
                              SingleChildScrollView(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox(height: 12),
                                    // Pulse/alarm icon
                                    Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: (order?.isExpressDelivery == true ? Colors.amber : Colors.redAccent)
                                            .withValues(alpha: 0.15),
                                        shape: BoxShape.circle,
                                      ),
                                child: Icon(
                                  order?.isExpressDelivery == true ? Icons.bolt : Icons.ring_volume,
                                  color: order?.isExpressDelivery == true ? Colors.amber : Colors.redAccent,
                                  size: 56,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                order?.isExpressDelivery == true ? 'EXPRESS ORDER ALARM!' : 'NEW ORDER ALARM!',
                                style: TextStyle(
                                  color: order?.isExpressDelivery == true ? Colors.amber : Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 8),
                              if (isLoading) ...[
                                const SizedBox(height: 32),
                                const Center(
                                  child: CircularProgressIndicator(color: Colors.redAccent),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Fetching order details...',
                                  style: TextStyle(color: Colors.grey[400], fontSize: 14),
                                ),
                                const SizedBox(height: 32),
                              ] else if (hasError || order == null) ...[
                                Text(
                                  'An order is waiting for acceptance.\nEscalation Step: $step',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: 16,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Order ID: $orderId',
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 24),
                              ] else ...[
                                // Order Info Details
                                Container(
                                  margin: const EdgeInsets.symmetric(vertical: 16),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.4),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: Colors.grey.shade800),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      _buildInfoRow('Order No', '#${order.orderNumber}', isBold: true),
                                      const Divider(color: Colors.grey, height: 16, thickness: 0.5),
                                      _buildInfoRow('Customer', order.customerName),
                                      _buildInfoRow('Phone', order.phone),
                                      _buildInfoRow('Address', order.addressLine1),
                                      if (order.notes != null && order.notes!.isNotEmpty)
                                        _buildInfoRow('Provision List', order.notes!, isHighlight: true),
                                      _buildInfoRow('Date Slot', order.dateSlot),
                                      _buildInfoRow('Amount', '₹${order.totalAmount.toStringAsFixed(2)}', isAmount: true),
                                    ],
                                  ),
                                ),
                                
                                // Items section
                                const Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'ITEMS',
                                    style: TextStyle(
                                      color: Colors.grey,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  constraints: const BoxConstraints(maxHeight: 180),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.grey.shade800, width: 0.5),
                                  ),
                                  child: ListView.separated(
                                    shrinkWrap: true,
                                    physics: const ClampingScrollPhysics(),
                                    padding: const EdgeInsets.all(12),
                                    itemCount: order.items.length,
                                    separatorBuilder: (_, __) => const Divider(color: Colors.grey, height: 12, thickness: 0.3),
                                    itemBuilder: (context, index) {
                                      final item = order.items[index];
                                      return Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  item.name,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                                if (item.unit != null)
                                                  Text(
                                                    item.unit!,
                                                    style: TextStyle(
                                                      color: Colors.grey[500],
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            'x${item.qty}',
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(width: 16),
                                          Text(
                                            '₹${(item.price * item.qty).toStringAsFixed(2)}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 24),
                              ],
                              
                              if (isAccepting)
                                const Center(
                                  child: CircularProgressIndicator(color: Colors.redAccent),
                                )
                              else
                                Column(
                                  children: [
                                    TextField(
                                      controller: _alarmCommentController,
                                      maxLines: 2,
                                      minLines: 1,
                                      style: const TextStyle(color: Colors.white, fontSize: 13),
                                      decoration: InputDecoration(
                                        hintText: 'Comment for customer on accept/reject (optional)...',
                                        hintStyle: TextStyle(color: Colors.grey[500], fontSize: 12),
                                        filled: true,
                                        fillColor: Colors.black.withValues(alpha: 0.35),
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(10),
                                          borderSide: BorderSide(color: Colors.grey.shade700),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(10),
                                          borderSide: BorderSide(color: Colors.grey.shade700),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 50,
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: order?.isExpressDelivery == true ? Colors.amber : Colors.redAccent,
                                          foregroundColor: order?.isExpressDelivery == true ? Colors.black : Colors.white,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          elevation: 4,
                                        ),
                                        onPressed: () async {
                                          // Immediately stop alarm sound and vibration
                                          NotificationService().stopAlarmSound();
                                          setOverlayState(() {
                                            isAccepting = true;
                                          });
                                          try {
                                            final comment = _alarmCommentController.text.trim();
                                            await apiService.acceptOrder(
                                              orderId,
                                              comment: comment.isNotEmpty ? comment : null,
                                              provisionStatus: 'Accepted',
                                            );
                                            _alarmCommentController.clear();
                                            NotificationService().stopAlarm();
                                            await _reloadData();
                                            final matched = _orders.firstWhere(
                                              (o) => o.id == orderId,
                                              orElse: () => order ?? OrderModel(
                                                id: orderId,
                                                orderNumber: '',
                                                customerName: '',
                                                phone: '',
                                                addressLine1: '',
                                                addressLine2: '',
                                                status: OrderStatus.confirmed,
                                                dateSlot: '',
                                                paymentMethod: '',
                                                items: [],
                                                timeline: [],
                                                subtotal: 0.0,
                                                gstAmount: 0.0,
                                                totalAmount: 0.0,
                                                discountAmount: 0.0,
                                              ),
                                            );
                                            if (mounted) {
                                              setState(() {
                                                _selectedOrder = matched;
                                                _currentScreen = 'order-detail';
                                              });
                                            }
                                          } catch (e) {
                                            debugPrint('Error accepting order: $e');
                                            setOverlayState(() {
                                              isAccepting = false;
                                            });
                                            if (parentContext.mounted) {
                                              ScaffoldMessenger.of(parentContext).showSnackBar(
                                                SnackBar(
                                                  content: Text('Failed to accept: ${e.toString()}'),
                                                  backgroundColor: Colors.red,
                                                ),
                                              );
                                            }
                                          }
                                        },
                                        child: const Text(
                                          'ACCEPT ORDER',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 42,
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.red.shade300,
                                          side: BorderSide(color: Colors.red.shade400),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                        onPressed: () async {
                                          NotificationService().stopAlarmSound();
                                          setOverlayState(() => isAccepting = true);
                                          try {
                                            final comment = _alarmCommentController.text.trim();
                                            final reason = comment.isNotEmpty
                                                ? comment
                                                : 'Order rejected by staff';
                                            await apiService.staffCancelOrder(
                                              orderId,
                                              reason: reason,
                                              comment: reason,
                                            );
                                            _alarmCommentController.clear();
                                            NotificationService().stopAlarm();
                                            await _reloadData();
                                          } catch (e) {
                                            setOverlayState(() => isAccepting = false);
                                            if (parentContext.mounted) {
                                              ScaffoldMessenger.of(parentContext).showSnackBar(
                                                SnackBar(
                                                  content: Text('Failed to reject: ${e.toString()}'),
                                                  backgroundColor: Colors.red,
                                                ),
                                              );
                                            }
                                          }
                                        },
                                        child: const Text(
                                          'REJECT ORDER',
                                          style: TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    TextButton(
                                      onPressed: () {
                                        NotificationService().stopAlarm();
                                      },
                                      child: Text(
                                        'MUTE / SILENCE',
                                        style: TextStyle(
                                          color: Colors.grey[400],
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
},
);
}

  Widget _buildInfoRow(String label, String value, {bool isBold = false, bool isAmount = false, bool isHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(
                color: isHighlight ? const Color(0xFF80CBC4) : Colors.grey[500],
                fontSize: 13,
                fontWeight: isHighlight ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: isAmount
                    ? const Color(0xFF4CAF50)
                    : (isHighlight
                        ? const Color(0xFF80CBC4)
                        : (isBold ? Colors.white : Colors.grey[300])),
                fontSize: 13,
                fontWeight: isBold || isAmount || isHighlight ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

