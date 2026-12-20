import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../models/order.dart';
import '../models/shop_product.dart';
import '../models/misc_purchase.dart';
import '../models/user_profile.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);

  @override
  String toString() => message;
}

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  String _baseUrl = ApiConfig.baseUrl;
  String? _token;
  UserProfileModel? _userProfile;

  String get baseUrl => _baseUrl;
  String? get token => _token;
  UserProfileModel? get userProfile => _userProfile;

  void setBaseUrl(String url) {
    _baseUrl = url;
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString('muciriz_custom_base_url', url);
    });
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final customUrl = prefs.getString('muciriz_custom_base_url');
    if (ApiConfig.useLocalBackend) {
      _baseUrl = ApiConfig.baseUrl;
      if (customUrl != null && customUrl != ApiConfig.localUrl) {
        await prefs.remove('muciriz_custom_base_url');
      }
    } else {
      _baseUrl = ApiConfig.baseUrl;
      if (customUrl != null && (customUrl.contains('localhost') || customUrl.contains('192.168.') || customUrl.contains(':3000'))) {
        await prefs.remove('muciriz_custom_base_url');
      }
    }
    _token = prefs.getString('muciriz_token');
    final savedStaff = prefs.getString('muciriz_staff');
    if (savedStaff != null) {
      try {
        final Map<String, dynamic> staffJson = json.decode(savedStaff);
        _userProfile = _mapBackendUserProfile(staffJson);
      } catch (e) {
        debugPrint('Failed to parse saved staff: $e');
      }
    }
  }

  Future<void> setSession(String token, Map<String, dynamic> staff) async {
    _token = token;
    _userProfile = _mapBackendUserProfile(staff);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('muciriz_token', token);
    await prefs.setString('muciriz_staff', json.encode(staff));
  }

  Future<void> logout() async {
    _token = null;
    _userProfile = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('muciriz_token');
    await prefs.remove('muciriz_staff');
  }

  bool get isAuthenticated => _token != null;

  Map<String, String> _getHeaders({bool isMultipart = false}) {
    final headers = <String, String>{};
    if (_token != null) {
      headers['Authorization'] = 'Bearer $_token';
    }
    if (!isMultipart) {
      headers['Content-Type'] = 'application/json';
    }
    return headers;
  }

  dynamic _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      return json.decode(response.body);
    } else {
      String errorMessage = 'HTTP Error ${response.statusCode}';
      try {
        final body = json.decode(response.body);
        if (body is Map) {
          if (body.containsKey('error') && body['error'] is Map) {
            final errorMap = body['error'] as Map;
            if (errorMap.containsKey('fields') && errorMap['fields'] is List && (errorMap['fields'] as List).isNotEmpty) {
              final fields = errorMap['fields'] as List;
              errorMessage = fields.map((f) {
                final str = f.toString();
                if (str.toLowerCase().contains('phone number must be in e.164 format') ||
                    str.toLowerCase().contains('phone: phone number must be in e.164 format')) {
                  return 'Phone number must include country code (e.g. +919876543210)';
                }
                return str;
              }).join('\n');
            } else if (errorMap.containsKey('message')) {
              errorMessage = errorMap['message'].toString();
            }
          } else if (body.containsKey('message')) {
            errorMessage = body['message'].toString();
          }
        }
      } catch (_) {}
      throw ApiException(errorMessage);
    }
  }

  // Auth
  Future<UserProfileModel> login(String phone, String password) async {
    final cleanedPhone = phone.startsWith('+') ? phone : '+91${phone.replaceAll(RegExp(r'\D'), '')}';
    final url = Uri.parse('$_baseUrl/auth/login/staff');
    
    final response = await http.post(
      url,
      headers: _getHeaders(),
      body: json.encode({'phone': cleanedPhone, 'password': password}),
    );
    
    final data = _handleResponse(response);
    final token = data['token'];
    final staff = data['staff'] as Map<String, dynamic>;
    await setSession(token, staff);
    return _userProfile!;
  }

  // Orders
  Future<List<OrderModel>> getOrders({String? locationId, String? state}) async {
    final queryParameters = <String, String>{
      'limit': '50',
    };
    if (locationId != null) {
      queryParameters['location'] = locationId;
    }
    if (state != null) {
      queryParameters['state'] = state;
    }
    
    final uri = Uri.parse('$_baseUrl/orders').replace(queryParameters: queryParameters);
    final response = await http.get(uri, headers: _getHeaders());
    final data = _handleResponse(response);
    
    final list = data['data'] as List;
    return list.map((o) => _mapBackendOrder(o)).toList();
  }

  Future<OrderModel> getOrderById(String id) async {
    final uri = Uri.parse('$_baseUrl/orders/$id');
    final response = await http.get(uri, headers: _getHeaders());
    final data = _handleResponse(response);
    return _mapBackendOrder(data);
  }

  String getInvoiceUrl(String orderId) {
    if (_token != null && _token!.isNotEmpty) {
      return '$_baseUrl/orders/$orderId/invoice?token=$_token';
    }
    return '$_baseUrl/orders/$orderId/invoice';
  }

  Future<void> updateOrderState(
    String id,
    String state, {
    String? comment,
    String? provisionStatus,
  }) async {
    final uri = Uri.parse('$_baseUrl/orders/$id/state');
    final body = <String, dynamic>{
      'state': state,
      if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
      if (provisionStatus != null) 'provisionStatus': provisionStatus,
    };
    final response = await http.patch(
      uri,
      headers: _getHeaders(),
      body: json.encode(body),
    );
    _handleResponse(response);
  }

  Future<void> staffCancelOrder(
    String id, {
    required String reason,
    String? comment,
  }) async {
    final uri = Uri.parse('$_baseUrl/orders/$id/staff-cancel');
    final response = await http.post(
      uri,
      headers: _getHeaders(),
      body: json.encode({
        'reason': reason.trim(),
        if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
      }),
    );
    _handleResponse(response);
  }

  Future<void> reviewProvisionList(
    String id, {
    required String status,
    String? comment,
  }) async {
    final uri = Uri.parse('$_baseUrl/orders/$id/provision-review');
    final response = await http.patch(
      uri,
      headers: _getHeaders(),
      body: json.encode({
        'status': status,
        if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
      }),
    );
    _handleResponse(response);
  }

  Future<void> confirmOrderPayment(String id, String collectedMethod) async {
    final uri = Uri.parse('$_baseUrl/orders/$id/payment');
    final response = await http.patch(
      uri,
      headers: _getHeaders(),
      body: json.encode({'collectedMethod': collectedMethod}),
    );
    _handleResponse(response);
  }

  Future<void> createShopSale({
    String? phone,
    String? customerName,
    required List<Map<String, dynamic>> items,
    required String paymentMethod,
    required String locationId,
  }) async {
    final uri = Uri.parse('$_baseUrl/orders/shop-sale');
    final payload = {
      if (phone != null && phone.isNotEmpty) 'phone': phone,
      if (customerName != null && customerName.isNotEmpty) 'customerName': customerName,
      'items': items,
      'paymentMethod': paymentMethod,
      'locationId': locationId,
    };
    final response = await http.post(
      uri,
      headers: _getHeaders(),
      body: json.encode(payload),
    );
    _handleResponse(response);
  }

  Future<void> createAdminOrder({
    required String phone,
    String? customerName,
    String? customerAddress,
    String? nearestLandmark,
    required String locationId,
    required String deliveryDate,
    String? deliveryTimeId,
    required String paymentMethod,
    required bool isPreOrder,
    required String saleType,
    String? staffId,
    String? notes,
    required List<Map<String, dynamic>> items,
  }) async {
    final uri = Uri.parse('$_baseUrl/orders/admin');
    final payload = {
      'phone': phone,
      if (customerName != null && customerName.isNotEmpty) 'customerName': customerName,
      if (customerAddress != null && customerAddress.isNotEmpty) 'customerAddress': customerAddress,
      if (nearestLandmark != null && nearestLandmark.isNotEmpty) 'nearestLandmark': nearestLandmark,
      'locationId': locationId,
      'deliveryDate': deliveryDate,
      if (deliveryTimeId != null) 'deliveryTimeId': deliveryTimeId,
      'paymentMethod': paymentMethod,
      'isPreOrder': isPreOrder,
      'saleType': saleType,
      if (staffId != null && staffId.isNotEmpty) 'staffId': staffId,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      'items': items,
    };
    final response = await http.post(
      uri,
      headers: _getHeaders(),
      body: json.encode(payload),
    );
    _handleResponse(response);
  }

  // Products
  Future<List<ShopProductModel>> getProducts({String? locationId}) async {
    final queryParameters = <String, String>{
      'limit': '100',
    };
    if (locationId != null) {
      queryParameters['location'] = locationId;
    }
    final uri = Uri.parse('$_baseUrl/products').replace(queryParameters: queryParameters);
    final response = await http.get(uri, headers: _getHeaders());
    final data = _handleResponse(response);
    final list = data['data'] as List;
    return list.map((p) => _mapBackendProduct(p, locationId: locationId)).toList();
  }

  // Categories & Locations
  Future<List<Map<String, dynamic>>> getCategories() async {
    final uri = Uri.parse('$_baseUrl/categories');
    final response = await http.get(uri, headers: _getHeaders());
    final data = _handleResponse(response);
    final list = data['data'] as List;
    return list.map((c) => c as Map<String, dynamic>).toList();
  }

  Future<List<Map<String, dynamic>>> getBrands() async {
    final uri = Uri.parse('$_baseUrl/brands');
    final response = await http.get(uri, headers: _getHeaders());
    final data = _handleResponse(response);
    final list = data['data'] as List;
    return list.map((b) => b as Map<String, dynamic>).toList();
  }

  Future<List<Map<String, dynamic>>> getLocations() async {
    final uri = Uri.parse('$_baseUrl/locations');
    final response = await http.get(uri, headers: _getHeaders());
    final data = _handleResponse(response);
    final list = data['data'] as List;
    return list.map((l) => l as Map<String, dynamic>).toList();
  }

  Future<List<Map<String, dynamic>>> getDeliveryTimes({String? locationId}) async {
    final queryParams = <String, String>{};
    if (locationId != null) {
      queryParams['location'] = locationId;
    }
    final uri = Uri.parse('$_baseUrl/delivery-times').replace(queryParameters: queryParams);
    final response = await http.get(uri, headers: _getHeaders());
    final data = _handleResponse(response);
    final list = data['data'] as List;
    return list.map((t) => t as Map<String, dynamic>).toList();
  }

  Future<List<Map<String, dynamic>>> getStaffList() async {
    try {
      final uri = Uri.parse('$_baseUrl/staff');
      final response = await http.get(uri, headers: _getHeaders());
      final data = _handleResponse(response);
      final list = data['data'] as List;
      return list.map((s) => s as Map<String, dynamic>).toList();
    } catch (e) {
      debugPrint('Failed to get staff list: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> searchCustomers(String search) async {
    final queryParams = <String, String>{'search': search};
    final uri = Uri.parse('$_baseUrl/customers').replace(queryParameters: queryParams);
    final response = await http.get(uri, headers: _getHeaders());
    final data = _handleResponse(response);
    final list = data['data'] as List;
    return list.map((c) => c as Map<String, dynamic>).toList();
  }

  Future<Map<String, dynamic>?> getCustomerActiveMembership({
    String? customerId,
    String? phone,
  }) async {
    try {
      final queryParams = <String, String>{};
      if (customerId != null) {
        queryParams['customerId'] = customerId;
      }
      if (phone != null) {
        queryParams['phone'] = phone;
      }
      final uri = Uri.parse('$_baseUrl/memberships/customer-active').replace(queryParameters: queryParams);
      final response = await http.get(uri, headers: _getHeaders());
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      return null;
    } catch (e) {
      debugPrint('Failed to fetch customer active membership: $e');
      return null;
    }
  }

  // Miscellaneous Purchases
  Future<List<MiscPurchaseModel>> getMiscPurchases({String? locationId}) async {
    final queryParameters = <String, String>{};
    if (locationId != null) {
      queryParameters['location'] = locationId;
    }
    final uri = Uri.parse('$_baseUrl/misc-purchases').replace(queryParameters: queryParameters);
    final response = await http.get(uri, headers: _getHeaders());
    final data = _handleResponse(response);
    final list = data['data'] as List;
    return list.map((p) => _mapBackendPurchase(p)).toList();
  }

  Future<void> createMiscPurchase({
    required String itemName,
    required String quantity,
    required double cost,
    required String notes,
    required String locationId,
    String? localImagePath,
    List<int>? fileBytes,
  }) async {
    final uri = Uri.parse('$_baseUrl/misc-purchases');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(_getHeaders(isMultipart: true));
    
    request.fields['itemName'] = itemName;
    request.fields['quantity'] = quantity;
    request.fields['cost'] = cost.toString();
    request.fields['notes'] = notes;
    request.fields['locationId'] = locationId;
    request.fields['purchaseDate'] = DateTime.now().toIso8601String().split('T').first;

    if (fileBytes != null && localImagePath != null) {
      final mimeType = _getMimeType(localImagePath);
      final multipartFile = http.MultipartFile.fromBytes(
        'receiptImage',
        fileBytes,
        filename: localImagePath.split('/').last,
        contentType: mimeType,
      );
      request.files.add(multipartFile);
    } else if (localImagePath != null && !kIsWeb) {
      final file = http.MultipartFile.fromPath(
        'receiptImage',
        localImagePath,
        contentType: _getMimeType(localImagePath),
      );
      request.files.add(await file);
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    _handleResponse(response);
  }

  // Stock & Procurement Purchases
  Future<void> updateStock({
    required String productId,
    required String locationId,
    required int delta,
  }) async {
    final uri = Uri.parse('$_baseUrl/stock/$productId/$locationId');
    final response = await http.patch(
      uri,
      headers: _getHeaders(),
      body: json.encode({'delta': delta}),
    );
    _handleResponse(response);
  }

  Future<void> createProcurementPurchase({
    required String productId,
    required dynamic locationIds,
    required double purchaseRate,
    required int quantityPurchased,
    required String supplierName,
    required String purchaseDate,
    required int grossWeight,
    required int netWeight,
  }) async {
    final uri = Uri.parse('$_baseUrl/purchases');
    final response = await http.post(
      uri,
      headers: _getHeaders(),
      body: json.encode({
        'productId': productId,
        'locationIds': locationIds,
        'purchaseRate': purchaseRate,
        'quantityPurchased': quantityPurchased,
        'supplierName': supplierName,
        'purchaseDate': purchaseDate,
        'grossWeight': grossWeight,
        'netWeight': netWeight,
      }),
    );
    _handleResponse(response);
  }

  Future<List<Map<String, dynamic>>> getProcurementPurchases({String? locationId}) async {
    try {
      final queryParams = <String, String>{};
      if (locationId != null) {
        queryParams['location'] = locationId;
      }
      final uri = Uri.parse('$_baseUrl/purchases').replace(queryParameters: queryParams);
      final response = await http.get(uri, headers: _getHeaders());
      final data = _handleResponse(response);
      final list = data['data'] as List;
      return list.map((p) => p as Map<String, dynamic>).toList();
    } catch (e) {
      debugPrint('Failed to get procurement purchases: $e');
      return [];
    }
  }

  // Create Product Submission
  Future<void> createProduct({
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
    List<int>? fileBytes,
  }) async {
    final uri = Uri.parse('$_baseUrl/products');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(_getHeaders(isMultipart: true));

    request.fields['name'] = name;
    request.fields['categoryId'] = categoryId;
    request.fields['brandId'] = brandId;
    request.fields['price'] = price.toString();
    request.fields['basePrice'] = basePrice.toString();
    request.fields['grossWeight'] = grossWeight.toString();
    request.fields['netWeight'] = netWeight.toString();
    request.fields['gstApplicable'] = gstApplicable.toString();
    request.fields['gstPercent'] = gstPercent.toString();
    request.fields['locationIds'] = json.encode(locationIds);
    request.fields['branchStocks'] = json.encode(branchStocks);

    if (fileBytes != null && localImagePath != null) {
      final mimeType = _getMimeType(localImagePath);
      final multipartFile = http.MultipartFile.fromBytes(
        'image',
        fileBytes,
        filename: localImagePath.split('/').last,
        contentType: mimeType,
      );
      request.files.add(multipartFile);
    } else if (localImagePath != null && !kIsWeb) {
      final file = http.MultipartFile.fromPath(
        'image',
        localImagePath,
        contentType: _getMimeType(localImagePath),
      );
      request.files.add(await file);
    } else {
      // Provide a mock image so backend's req.file requirement is satisfied
      final mockImageBytes = [
        137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 11, 73, 68, 65, 84, 120, 156, 99, 96, 0, 1, 0, 0, 5, 0, 1, 13, 10, 45, 180, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130
      ];
      final multipartFile = http.MultipartFile.fromBytes(
        'image',
        mockImageBytes,
        filename: 'product_image.png',
        contentType: MediaType('image', 'png'),
      );
      request.files.add(multipartFile);
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    _handleResponse(response);
  }

  // Device & Push Notifications
  Future<void> registerDeviceToken(String fcmToken) async {
    final uri = Uri.parse('$_baseUrl/auth/staff/device');
    final response = await http.post(
      uri,
      headers: _getHeaders(),
      body: json.encode({'fcmToken': fcmToken}),
    );
    _handleResponse(response);
  }

  Future<void> ringAckOrder(String orderId) async {
    final uri = Uri.parse('$_baseUrl/orders/$orderId/ring-ack');
    final response = await http.post(
      uri,
      headers: _getHeaders(),
    );
    _handleResponse(response);
  }

  Future<void> logAttendance({
    required String actionType,
    String? latitude,
    String? longitude,
  }) async {
    final uri = Uri.parse('$_baseUrl/attendance');
    final payload = {
      'actionType': actionType,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
    };
    final response = await http.post(
      uri,
      headers: _getHeaders(),
      body: json.encode(payload),
    );
    _handleResponse(response);
  }

  Future<List<Map<String, dynamic>>> getMyAttendanceLogs() async {
    final uri = Uri.parse('$_baseUrl/attendance/my');
    final response = await http.get(uri, headers: _getHeaders());
    final data = _handleResponse(response);
    final list = data['data'] as List;
    return list.map((e) => e as Map<String, dynamic>).toList();
  }

  Future<void> acceptOrder(
    String orderId, {
    String? comment,
    String? provisionStatus,
  }) async {
    final uri = Uri.parse('$_baseUrl/orders/$orderId/accept');
    final response = await http.post(
      uri,
      headers: _getHeaders(),
      body: json.encode({
        if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
        if (provisionStatus != null) 'provisionStatus': provisionStatus,
      }),
    );
    _handleResponse(response);
  }

  MediaType _getMimeType(String path) {
    final extension = path.split('.').last.toLowerCase();
    switch (extension) {
      case 'jpg':
      case 'jpeg':
        return MediaType('image', 'jpeg');
      case 'png':
        return MediaType('image', 'png');
      case 'webp':
        return MediaType('image', 'webp');
      case 'avif':
        return MediaType('image', 'avif');
      default:
        return MediaType('application', 'octet-stream');
    }
  }

  // Mapper utilities
  UserProfileModel _mapBackendUserProfile(Map<String, dynamic> staff) {
    final perms = staff['permissions'] as Map? ?? const {};
    return UserProfileModel(
      id: staff['id']?.toString(),
      name: staff['name'] ?? 'Staff Member',
      phone: staff['phone'] ?? '',
      role: staff['role'] == 'staff' ? 'Delivery Staff' : staff['role']?.toString().toUpperCase() ?? 'Staff Member',
      avatar: staff['avatar'] ?? 'https://lh3.googleusercontent.com/aida-public/AB6AXuB0XLDSX7JhXs9-7j0-QGGurLa7igMON7HD2NwOlLVEDC2MqvV_ECN1cxu9YKmyZYjVoWW2sZFepJDOP8wK5mYlg2iwh8hR36ca_pUXzp6e62h1KXDbIvMfKsim7E9XWpA2-l5VvyKPftT0IX0pfwB24pJ4lcJJA7hey3p5rZLF7ZRwcEV_ynztYrgyNHn6QxPgx4hgHRPKcOsc3YIXt79EQxo-X6m2RkF9AlmrKVydVqdaEgTiES5Bw_Wi2Hw2gSooQFKfPe80_aem',
      assignedLocations: (staff['locations'] as List? ?? []).map((l) => l['name']?.toString() ?? '').toList(),
      permissions: [
        StaffPermissionModel(id: '1', name: 'View Orders', granted: perms['viewAllOrders'] == true),
        StaffPermissionModel(id: '2', name: 'Confirm Order', granted: perms['confirmOrder'] == true),
        StaffPermissionModel(id: '3', name: 'Confirm Delivery', granted: perms['confirmDelivery'] == true),
        StaffPermissionModel(id: '4', name: 'Confirm Payment', granted: perms['confirmPayment'] == true),
        StaffPermissionModel(id: '5', name: 'Add Products', granted: perms['addProducts'] == true),
        StaffPermissionModel(id: '6', name: 'Update Stock', granted: perms['updateStock'] == true),
        StaffPermissionModel(id: '7', name: 'Misc Purchases', granted: perms['recordMiscPurchase'] == true),
        StaffPermissionModel(id: '8', name: 'Shop Sales', granted: perms['recordMiscPurchase'] == true),
      ],
    );
  }

  OrderModel _mapBackendOrder(dynamic o) {
    final itemsList = o['items'] as List? ?? const [];

    final statusStr = o['state']?.toString().toUpperCase() ?? 'PENDING';
    OrderStatus status;
    switch (statusStr) {
      case 'PENDING':
        status = OrderStatus.pending;
        break;
      case 'CONFIRMED':
      case 'ORDERCONFIRMED':
        status = OrderStatus.confirmed;
        break;
      case 'OUTFORDELIVERY':
        status = OrderStatus.outForDelivery;
        break;
      case 'DELIVERED':
        status = OrderStatus.delivered;
        break;
      case 'COMPLETED':
        status = OrderStatus.completed;
        break;
      case 'CANCELLED':
        status = OrderStatus.cancelled;
        break;
      default:
        status = OrderStatus.pending;
    }

    final total = double.tryParse(o['total']?.toString() ?? '0.0') ?? 0.0;
    final subtotal = double.tryParse(o['subtotal']?.toString() ?? '0.0') ?? (total / 1.05);
    final gstAmount = double.tryParse(o['gstTotal']?.toString() ?? o['gstAmount']?.toString() ?? '0.0') ?? (total - subtotal);
    final discountAmount = double.tryParse(o['discountTotal']?.toString() ?? '0.0') ?? 0.0;

    List<TimelineItem> parsedTimeline = [];
    if (o['timeline'] is Map) {
      final Map<String, dynamic> tlMap = o['timeline'];
      tlMap.forEach((key, val) {
        if (val != null && val is Map) {
          final at = val['at']?.toString() ?? '';
          final by = val['by'] as Map?;
          final byName = by?['name']?.toString() ?? 'System';
          String title = key;
          if (key == 'placed') title = 'Order Placed';
          else if (key == 'orderConfirmed') title = 'Order Confirmed';
          else if (key == 'outForDelivery') title = 'Out for Delivery';
          else if (key == 'delivered') title = 'Delivered';
          else if (key == 'paymentConfirmed') title = 'Payment Confirmed / Completed';
          else if (key == 'cancelled') title = 'Cancelled';

          parsedTimeline.add(TimelineItem(
            id: key,
            title: title,
            subtitle: 'Acted by: $byName',
            timestamp: at.isNotEmpty
                ? DateTime.parse(at).toLocal().toString().substring(11, 16)
                : '',
            completed: true,
            isCurrent: false,
          ));
        }
      });
      final orderMap = {'placed': 1, 'orderConfirmed': 2, 'outForDelivery': 3, 'delivered': 4, 'paymentConfirmed': 5, 'cancelled': 6};
      parsedTimeline.sort((a, b) => (orderMap[a.id] ?? 0).compareTo(orderMap[b.id] ?? 0));
    } else if (o['timeline'] is List) {
      final list = o['timeline'] as List;
      for (var t in list) {
        if (t is Map) {
          parsedTimeline.add(TimelineItem(
            id: t['id']?.toString() ?? '',
            title: t['state'] ?? '',
            subtitle: 'Acted by: ${t['actedByName'] ?? 'System'}',
            timestamp: t['createdAt'] != null
                ? DateTime.parse(t['createdAt']).toLocal().toString().substring(11, 16)
                : '',
            completed: true,
            isCurrent: false,
          ));
        }
      }
    }

    final deliveryTimeMap = o['deliveryTime'] as Map?;
    final isExpress = deliveryTimeMap != null &&
        (deliveryTimeMap['label'] ?? '').toString().toLowerCase().contains('express');

    String? note = (o['notes'] ?? o['feedback'])?.toString().trim();
    if ((note == null || note.isEmpty) && o['deliveryAddressSnapshot'] != null) {
      final snap = o['deliveryAddressSnapshot'].toString();
      final noteMatch = RegExp(r'\(Note:\s*(.*?)\)').firstMatch(snap);
      if (noteMatch != null) {
        note = noteMatch.group(1)?.trim();
      }
    }

    String cleanAddress = o['deliveryAddressSnapshot'] ?? o['customer']?['deliveryAddress'] ?? 'Walk-in Sale';
    if (note != null && note.isNotEmpty && cleanAddress.contains('(Note:')) {
      cleanAddress = cleanAddress.replaceAll(RegExp(r'\s*\(Note:\s*.*?\)\s*'), '').trim();
    }

    return OrderModel(
      id: o['id']?.toString() ?? '',
      orderNumber: o['orderNumber']?.toString() ?? '',
      customerName: o['customer']?['name'] ?? o['shopSaleCustomerName'] ?? 'Walk-in Customer',
      phone: o['customer']?['phone'] ?? o['shopSalePhone'] ?? '',
      addressLine1: cleanAddress,
      addressLine2: '',
      status: status,
      isPreOrder: o['isPreOrder'] == true,
      isExpressDelivery: isExpress,
      notes: (note != null && note.isNotEmpty) ? note : null,
      provisionReviewStatus: o['provisionReviewStatus']?.toString(),
      staffComment: o['staffComment']?.toString(),
      reviewedByName: o['reviewedByName']?.toString(),
      reviewedByRole: o['reviewedByRole']?.toString(),
      reviewedAt: o['reviewedAt'] != null
          ? DateTime.tryParse(o['reviewedAt'].toString())
          : null,
      dateSlot: o['deliveryDate'] ?? '',
      paymentMethod: o['paymentMethodCollected'] ?? o['paymentMethodPreference'] ?? 'Cash',
      storeCreditAvailable: 0.0,
      subtotal: subtotal,
      gstAmount: gstAmount,
      totalAmount: total,
      discountAmount: discountAmount,
      items: itemsList.map((item) {
        final lineTotal = double.tryParse(item['lineTotalWithGst']?.toString() ?? '0.0') ?? 0.0;
        final qty = (item['quantity'] as num?)?.toDouble() ?? 1.0;
        final unitPrice = double.tryParse(item['unitPriceSnapshot']?.toString() ?? '') ?? 
            (qty > 0 ? (lineTotal / qty) : lineTotal);
        final discountPercent = (item['discountPercentSnapshot'] as num?)?.toInt() ?? 0;
        final isMembership = item['isMembershipDiscountApplied'] == true;
        final gst = double.tryParse(item['gstPercentSnapshot']?.toString() ?? '') ?? 
            double.tryParse(item['gstPercent']?.toString() ?? '0.0') ?? 0.0;

        return OrderItem(
          id: item['id']?.toString() ?? '',
          name: item['productNameSnapshot'] ?? '',
          sku: item['product']?['id']?.toString() ?? '',
          price: qty > 0 ? (lineTotal / qty) : lineTotal,
          qty: qty.toInt(),
          unit: item['product']?['netWeight'] != null ? '${item['product']?['netWeight']}g' : 'unit',
          gstPercent: gst,
          image: _normalizeImageUrl(item['product']?['imageUrl']?.toString()),
          unitPrice: unitPrice,
          discountPercent: discountPercent,
          isMembershipDiscount: isMembership,
          lineTotalWithGst: lineTotal,
        );
      }).toList(),
      timeline: parsedTimeline,
      assignedStaffId: o['staffHandling']?['id']?.toString() ?? o['assignedStaff']?['id']?.toString(),
      locationId: o['locationId']?.toString(),
      locationName: o['locationName']?.toString(),
    );
  }

  ShopProductModel _mapBackendProduct(dynamic p, {String? locationId}) {
    int stockVal = 0;
    if (p['stock'] != null && p['stock'] is Map) {
      final stockMap = p['stock'] as Map;
      if (locationId != null && stockMap.containsKey(locationId)) {
        final locStock = stockMap[locationId];
        if (locStock != null && locStock is Map) {
          stockVal = (locStock['count'] as num?)?.toInt() ?? 0;
        }
      } else {
        for (var locStock in stockMap.values) {
          if (locStock != null && locStock is Map) {
            stockVal += (locStock['count'] as num?)?.toInt() ?? 0;
          }
        }
      }
    } else {
      stockVal = p['stockCount'] as int? ?? 0;
    }

    StockStatus status;
    if (stockVal == 0) {
      status = StockStatus.outOfStock;
    } else if (stockVal <= 5) {
      status = StockStatus.lowStock;
    } else {
      status = StockStatus.inStock;
    }

    final categoryName = (p['category']?['name'] ?? p['categoryName'] ?? 'General').toString();
    final imgUrl = _normalizeImageUrl(p['imageUrl']?.toString());

    return ShopProductModel(
      id: p['id'] ?? '',
      name: p['name'] ?? '',
      brandId: p['brandId']?.toString(),
      brandName: p['brandName']?.toString() ?? 'No Brand',
      categoryId: p['categoryId']?.toString(),
      category: categoryName,
      price: (double.tryParse(p['price']?.toString() ?? '0.0') ?? 0.0),
      unit: p['netWeight'] != null ? '${p['netWeight']}g' : (p['unit'] ?? 'unit'),
      image: imgUrl,
      stockStatus: status,
      lowStockText: stockVal <= 5 ? '$stockVal left' : null,
      cartQty: 0,
      stockCount: stockVal,
      grossWeight: p['grossWeight'] != null ? (int.tryParse(p['grossWeight'].toString()) ?? 0) : null,
      netWeight: p['netWeight'] != null ? (int.tryParse(p['netWeight'].toString()) ?? 0) : null,
      gstApplicable: p['gstApplicable'] != null
          ? (p['gstApplicable'] is bool ? p['gstApplicable'] : p['gstApplicable'].toString().toLowerCase() == 'true')
          : null,
      gstPercent: p['gstPercent'] != null ? int.tryParse(p['gstPercent'].toString()) : null,
    );
  }

  MiscPurchaseModel _mapBackendPurchase(dynamic p) {
    return MiscPurchaseModel(
      id: p['id'] ?? '',
      item: p['itemName'] ?? '',
      qty: p['quantity']?.toString() ?? '1',
      cost: (double.tryParse(p['cost']?.toString() ?? '0.0') ?? 0.0),
      date: p['purchaseDate'] ?? p['createdAt']?.toString().substring(0, 10) ?? '',
      notes: p['notes'] ?? '',
      receiptAttached: p['receiptImageUrl'] != null,
      receiptImage: p['receiptImageUrl'],
    );
  }

  String _normalizeImageUrl(String? path) {
    if (path == null || path.isEmpty) return 'https://via.placeholder.com/150';
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final cleanBaseUrl = _baseUrl.endsWith('/v1') ? _baseUrl.substring(0, _baseUrl.length - 3) : _baseUrl;
    if (path.startsWith('/')) {
      return '$cleanBaseUrl$path';
    }
    return '$cleanBaseUrl/$path';
  }
}
