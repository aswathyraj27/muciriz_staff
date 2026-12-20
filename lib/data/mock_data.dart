import '../models/order.dart';
import '../models/shop_product.dart';
import '../models/misc_purchase.dart';
import '../models/product_submission.dart';
import '../models/user_profile.dart';

class MockData {
  static UserProfileModel get initialUserProfile => UserProfileModel(
        name: 'Rajesh Kumar',
        phone: '+91 90123 45678',
        role: 'Delivery Staff',
        avatar:
            'https://lh3.googleusercontent.com/aida-public/AB6AXuB0XLDSX7JhXs9-7j0-QGGurLa7igMON7HD2NwOlLVEDC2MqvV_ECN1cxu9YKmyZYjVoWW2sZFepJDOP8wK5mYlg2iwh8hR36ca_pUXzp6e62h1KXDbIvMfKsim7E9XWpA2-l5VvyKPftT0IX0pfwB24pJ4lcJJA7hey3p5rZLF7ZRwcEV_ynztYrgyNHn6QxPgx4hgHRPKcOsc3YIXt79EQxo-X6m2RkF9AlmrKVydVqdaEgTiES5Bw_Wi2Hw2gSooQFKfPe80_aem',
        assignedLocations: ['Ernakulam', 'Fort Kochi'],
        permissions: [
          StaffPermissionModel(id: '1', name: 'View Orders', granted: true),
          StaffPermissionModel(id: '2', name: 'Confirm Order', granted: true),
          StaffPermissionModel(id: '3', name: 'Confirm Delivery', granted: true),
          StaffPermissionModel(id: '4', name: 'Confirm Payment', granted: true),
          StaffPermissionModel(id: '5', name: 'Add Products', granted: true),
          StaffPermissionModel(id: '6', name: 'Update Stock', granted: true),
          StaffPermissionModel(id: '7', name: 'Misc Purchases', granted: false),
          StaffPermissionModel(id: '8', name: 'Shop Sales', granted: false),
        ],
      );

  static List<OrderModel> get initialOrders => [
        OrderModel(
          id: 'M2026#00015',
          orderNumber: '#MUC-0015',
          customerName: 'Rajesh Kumar',
          phone: '+91 98765 43210',
          addressLine1: 'Flat 4B, Blue Meadows',
          addressLine2: 'Kochi, Kerala',
          status: OrderStatus.confirmed,
          isPreOrder: true,
          dateSlot: 'Tomorrow, 10AM - 12PM',
          paymentMethod: 'GPay',
          storeCreditAvailable: 240,
          items: [
            OrderItem(
              id: 'i1',
              name: 'Seer Fish (Surmai) 1kg',
              sku: 'FSH-092-SRM',
              price: 800,
              qty: 1,
              gstPercent: 5,
              image:
                  'https://lh3.googleusercontent.com/aida-public/AB6AXuBmKdrqtDcUu5s-ty16ScWRCMExgdPWvvSSGKU3BhBY0dZNykNETH2r_b9vJR3QPJTTrxBQvczX7xjv9maqsN5h7iDPQZsvPuah7g8Azk4IsiHshTYY4l9Oig2B8uZ2ORl1wcX-MgAtNoW3ZjQde0ZE_fE1VzWHEk2a4yLwv87ikKeeY3a1tP1GSyCyuggrTsVeu4Xh8Q10QJ0RLPpthIZv7MSBvpymdtwPaTUzC_tMuM9BszDx7zInic78N5zy0kvqdYUNYypcXqDV',
              unitPrice: 761.90,
              discountPercent: 0,
              isMembershipDiscount: false,
              lineTotalWithGst: 800.0,
            ),
            OrderItem(
              id: 'i2',
              name: 'Fresh Spinach 500g',
              sku: 'VEG-301-SPN',
              price: 50,
              qty: 1,
              image:
                  'https://lh3.googleusercontent.com/aida-public/AB6AXuAucjCJmdk_qmWc0kPITjSWdetJ90Ru3nHPYsnZgWQlgH8yFozNG7NxxlCpTvrBhiGk9w7-v19h7eA1eajqO3O4YEeyoR7uMVWuTlS0u2vce7y2loQ4vc2kHABvF0xIlIGXMEMe-TVVtA32ks2_XWBA1nC64WL4V0neJ52Fi8j3-xwWaD31f8HiOYoUshsbB1EbjK36At59LSZiHq9pDfPgZ2bO9QsOpvuzN3aXBP40tGHbV8lvmd4mSeM7Pan24wd_7br1XwBp4SpR',
              unitPrice: 50.0,
              discountPercent: 0,
              isMembershipDiscount: false,
              lineTotalWithGst: 50.0,
            ),
            OrderItem(
              id: 'i3',
              name: 'Chicken Breast 1kg',
              sku: 'MT-550-CHB',
              price: 400,
              qty: 1,
              image:
                  'https://lh3.googleusercontent.com/aida-public/AB6AXuBVS1ZhDewPqmV5HErO107MZ5sNybHsefxbcpX7wMOmfIvjK1OWdZnz-_MTlYB58GFAGkdXYDajoTKzBdpu-okpaDMmYHCdxn7CXiMcbSC3APhun-cqmkwkE2IEQKXSYE9TTLklnAJKZi2eGr83nYfwgUvQw6cfrpTS5Qc31jwsfdMpNk7TijeoKWXpcbJhEOHZhfFzOZ82meDxi3mGkZXQbhaEG4o9E91pHaE6a_laCj1yzxefnQfNUCqnGmkHYeJp5J4fhg-diGbH',
              unitPrice: 400.0,
              discountPercent: 0,
              isMembershipDiscount: false,
              lineTotalWithGst: 400.0,
            ),
          ],
          timeline: [
            TimelineItem(
              id: 't1',
              title: 'Order Placed',
              subtitle: 'Customer initiated through app',
              timestamp: '10 May, 09:15 AM',
              completed: true,
            ),
            TimelineItem(
              id: 't2',
              title: 'Order Confirmed',
              subtitle: 'Verified by Staff: Aman',
              timestamp: '10 May, 11:30 AM',
              completed: true,
            ),
            TimelineItem(
              id: 't3',
              title: 'Pending Delivery',
              subtitle: "Awaiting dispatch for tomorrow's slot",
              timestamp: 'Scheduled',
              completed: false,
              isCurrent: true,
            ),
          ],
          subtotal: 1190,
          gstAmount: 60,
          totalAmount: 1250,
          discountAmount: 0.0,
        ),
        OrderModel(
          id: 'M2026#00012',
          orderNumber: '#MUC-0012',
          customerName: 'Anita Sharma',
          phone: '+91 98111 22334',
          addressLine1: 'Building 12, MG Road',
          addressLine2: 'Kochi, Kerala',
          status: OrderStatus.confirmed,
          dateSlot: 'Today, 2PM - 4PM',
          paymentMethod: 'Cash',
          items: [],
          timeline: [],
          subtotal: 2280,
          gstAmount: 120,
          totalAmount: 2400,
          discountAmount: 0.0,
        ),
        OrderModel(
          id: 'M2026#00010',
          orderNumber: '#MUC-0010',
          customerName: 'John Doe',
          phone: '+91 97777 66655',
          addressLine1: 'Villa 8, Beach Rd',
          addressLine2: 'Fort Kochi, Kerala',
          status: OrderStatus.delivered,
          dateSlot: 'Today, 9AM - 11AM',
          paymentMethod: 'GPay',
          items: [],
          timeline: [],
          subtotal: 810,
          gstAmount: 40,
          totalAmount: 850,
          discountAmount: 0.0,
        ),
        OrderModel(
          id: 'M2026#00008',
          orderNumber: '#MUC-0008',
          customerName: 'Priya V.',
          phone: '+91 95555 44332',
          addressLine1: '33 Heritage Lane',
          addressLine2: 'Ernakulam, Kerala',
          status: OrderStatus.completed,
          dateSlot: 'Yesterday',
          paymentMethod: 'Cash',
          items: [],
          timeline: [],
          subtotal: 1710,
          gstAmount: 90,
          totalAmount: 1800,
          discountAmount: 0.0,
        ),
      ];

  static List<ShopProductModel> get initialShopProducts => [
        ShopProductModel(
          id: 'sp1',
          name: 'Premium King Fish',
          category: 'Fish',
          unit: '1kg',
          price: 750,
          image:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuDrrgCW6Hy5uZUFCWzX64dwiGJZmvb9VaPB_v9cnBStYmy3fgH1cKRj77MBZwyueOwYaR4TJuZ1Bc7fQOtQFUFYJW9GSj4XQYrsnxtr0UVgaPe9ZnltjMCk_vUzR1tuUuUFD1j9_xq3U8w9EcuCxWJIDurxyUHukeuwGXt0J5DnrICBALeYWYwxf__P_RnSUgX9UBTp6KR_UmqZiEfmtoTlWBMHGCnJHUWa2Rxpebqyr627UjkNfsyhd2aItIx3Y7qsDcjaEWaavGOG',
          cartQty: 2,
        ),
        ShopProductModel(
          id: 'sp2',
          name: 'Seer Fish (Surmai)',
          category: 'Fish',
          unit: '1kg',
          price: 800,
          image:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuDt93b2ZIbHt5Ih4-5_n6YsW7L9MoQn_zyOCZboCzTAnq0851AEX34DbdSYkTXFo1u7MdhhXC4xg-8vcosKj9j4bPzCFDKNVk47ueeyJMNwd3cPj3bFzC7CALrP8DUzTr6PfugZMuvQ6xRjKm-KvEh6N3qTQzUnukqnl4__7pzM-Ji0GHYgfx36wx-KHOR38wj4KJdxfHQMxO9bNiPfkR5FT0Fa2LfI5ibV4T7f0gxeBk1uPYnaf3rJk6-BIB72YI-l0iton6qkRBKy',
          cartQty: 0,
        ),
        ShopProductModel(
          id: 'sp3',
          name: 'Sardines (Mathi)',
          category: 'Fish',
          unit: '500g',
          price: 180,
          image:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuCql3voCn7C7-xT-nkl16ZR4uttqi5_TcWu7VYxuFiRTtiCIcbMfsQI0bJHe9gJppqpZf4ty-q7qBg6rg_GfKBLwRUAVYvQhOAish3ghW51tAfzLqBjabYuruHAMPMC5TVj5M0vCfMneG_j0YfvV678H_CcM0ErAjfYwPPRogVBu9NXkX7fga8GNiDMbb_dKHZ-TURebop3GAZAdLoUIIUXcd95V_cCJwS4b3TXKkPIop8Tlja8Kkt2hyc6nucOc7dCP5Hl5F2W5ALi',
          cartQty: 0,
        ),
        ShopProductModel(
          id: 'sp4',
          name: 'Pomfret',
          category: 'Fish',
          unit: '1kg',
          price: 850,
          image:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuDBaVZIVP6QbhMkTlKgR3q0HiAcofeA36lAYeDxzkKUj7Pdo8pSBdfJHAfW1nihdKQrQELmn5aJ0bSB9GEifV6Vgmf5uce1Ui25XZe-F7iGY45LslP_UeOcvnfK6iWshPyasCfU5g-1Gaq55T2Odz7d8K8A8OU4Ovf0OWTzLfhi9ao-wS9CtDkmxa-nOVL_BtVO_97PJVyIW5Xeo9Vvo7Kna6RgCAY322GAg-rvNw5ZC9vhn2YRmFEmrWpBS4GlkZTof8lVlwtkuRbo',
          stockStatus: StockStatus.lowStock,
          lowStockText: 'LOW: 3 LEFT',
          cartQty: 0,
        ),
        ShopProductModel(
          id: 'sp5',
          name: 'Mackerel',
          category: 'Fish',
          unit: '500g',
          price: 400,
          image:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuA58HUz7yQwmQ20yFtQPNBCR--D17Tu5hvZbC9PN8dLjYbt51eV7zKHiGMeyUAF1edt-OtgQWCQSi37lLow630-mn8MlmiF1DlDp6MXg94MV9CIVccI4S7avYlPaly-JGJ5vJ9QKqHPwRc5p_MA9_BxgNPGI3wQndXJOApFnASUI69in6nqgIvgZ36MsQKoOe4KTZ73CTKcMytbJrC1HsW8P1PtosEyL5s39OLMT9G1GhOSOyZaI2I225BnW98E-HyzKssX0WOZzems',
          stockStatus: StockStatus.lowStock,
          lowStockText: 'Low Stock',
          cartQty: 0,
        ),
        ShopProductModel(
          id: 'sp6',
          name: 'Tiger Prawns',
          category: 'Fish',
          unit: '500g',
          price: 950,
          image:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuBWTtFC3pfoXdTAAuZT4sHsWExW2LCrpyuSvvMoG03BHtKx3SilsvgSMablnSL2wWDcP5lqkWScadyU_q1KETbhre1Oq7l8H0lLwwMTZmVct-MSjHPdspbGJaTNgh2LJaz3xVJHRAdu-IaVyIm3Dacd4OjrHvwlyki8LKfmCNIvYDiEk0vP3NEVv7-jH_A1erXzTuIG-oLrwVXVxxTd-EHNKc2xsM36yGMwaMgnY2FLJMmC7UBPodofi7ulRLsprGyvuKu1E16ytBsS',
          stockStatus: StockStatus.outOfStock,
          cartQty: 0,
        ),
      ];

  static List<MiscPurchaseModel> get initialMiscPurchases => [
        MiscPurchaseModel(
          id: 'p1',
          item: 'Plastic bags',
          qty: '100 pcs',
          cost: 500,
          date: '15 Jan 2026',
          notes: 'For packing fish orders',
          receiptAttached: true,
          receiptImage:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuDThEF4L90RcX9CDTlccAJMlJVXxz4LFx2gYPDyPmdW-DT-55UPHv6kcUKPo-EoI3B9nS8UKqgBJd0b_dL0kWvhveNCmzMCiftLZe32XPKkY_I-WMqwA6VBTVhz0DFKHzQHv2-PdrYHnxPqqv7N8gHWqlwfkatS17YxY14e3do_2GLEo_Z4aiNdYXGfOKaUgv55gv5shk0BLRfUbSBcSugZNZGvoq126kD-pGYA96XUT7_e6gS4Fkg2o6nvFJbwehi0JI_U2yvDBNxH',
        ),
        MiscPurchaseModel(
          id: 'p2',
          item: 'Ice blocks',
          qty: '20 kg',
          cost: 300,
          date: '15 Jan 2026',
          notes: 'Cooling for warehouse stock',
          receiptAttached: false,
        ),
        MiscPurchaseModel(
          id: 'p3',
          item: 'Packaging Tape',
          qty: '2 rolls',
          cost: 150,
          date: '14 Jan 2026',
          notes: 'Stationery',
          receiptAttached: false,
        ),
      ];

  static List<ProductSubmissionModel> get initialProductSubmissions => [
        ProductSubmissionModel(
          id: 'sub1',
          name: 'Rohu Fish',
          category: 'Fish',
          grossWeight: '1.2kg',
          netWeight: '1.0kg',
          price: 350,
          gstPercentage: '5%',
          enableGst: true,
          status: 'Pending Approval',
          image:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuAk6RgJO8ieS1D-_ofsJ_tjLm4B0R15xg6e9Ag_BydqcaR18iZXdkbhyCuugTt3TxhX5cwQIjU4UIrQa88U4PBAuw5o4MG9S_1GF8I5uHVZEZfMlpAnddM_5xgsAPHerx9yKfNpQKtSkNH7MkEbbcj689MAKlyMuLadcQT_dJFwZ1o3n0vEUvdP6oDPVhkMjQgLoQBGE--PcltkCmclbLqYez9hUQCuXAd8dRh63kQUeZzWZJyrhBeCSh56rB6qizaiWf960xIahkRP',
          addedTime: 'Today, 10:45 AM',
        ),
      ];
}
