import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:yeva_coffee/core/constants/app_colors.dart';
import 'package:yeva_coffee/features/auth/presentation/pages/auth_wrapper.dart';
import 'package:yeva_coffee/features/order/presentation/pages/my_orders_page.dart';
import 'package:yeva_coffee/features/admin/presentation/pages/admin_dashboard.dart';
import 'package:yeva_coffee/features/admin/presentation/pages/live_orders_page.dart';
import 'package:provider/provider.dart';
import 'package:yeva_coffee/features/order/presentation/providers/cart_provider.dart';
import 'package:yeva_coffee/features/home/presentation/pages/notifications_page.dart';
import 'package:yeva_coffee/features/menu/presentation/pages/favorites_page.dart';
import 'package:yeva_coffee/features/home/presentation/providers/notification_provider.dart'; 
import 'package:share_plus/share_plus.dart';
import 'package:yeva_coffee/core/services/loyalty_service.dart';
import 'package:yeva_coffee/features/loyalty/presentation/pages/loyalty_page.dart';
import 'package:yeva_coffee/features/home/presentation/pages/help_center_page.dart';
import 'package:yeva_coffee/features/home/presentation/pages/allergens_page.dart';
import 'package:yeva_coffee/features/profile/presentation/pages/my_tickets_page.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  Future<void> _signOut(BuildContext context) async {
    if (context.mounted) {
      context.read<CartProvider>().clear();
    }
    await FirebaseAuth.instance.signOut();
    if (context.mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const AuthWrapper()),
        (route) => false,
      );
    }
  }

  void _showCustomSnackBar(BuildContext context, String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(
            color: isError ? Colors.white : AppColors.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: isError ? AppColors.error : AppColors.surface,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final passwordController = TextEditingController();
    bool isLoading = false;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppColors.background,
          title: const Text('Hesabı Kalıcı Olarak Sil', style: TextStyle(color: AppColors.error, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Bu işlem geri alınamaz. Hesabınız, puanlarınız ve tüm verileriniz silinecektir.',
                style: TextStyle(color: AppColors.onBackground, fontSize: 14),
              ),
              const SizedBox(height: 20),
              const Text(
                'Onaylamak için şifrenizi girin:',
                style: TextStyle(color: AppColors.onBackground, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: passwordController,
                obscureText: true,
                style: const TextStyle(color: AppColors.onBackground),
                decoration: InputDecoration(
                  labelText: 'Şifre',
                  labelStyle: TextStyle(color: AppColors.onBackground.withValues(alpha: 0.6)),
                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppColors.onBackground.withValues(alpha: 0.2))),
                  focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: AppColors.error)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isLoading ? null : () => Navigator.pop(context),
              child: const Text('İptal', style: TextStyle(color: AppColors.onBackground)),
            ),
            ElevatedButton(
              onPressed: isLoading
                  ? null
                  : () async {
                      if (passwordController.text.isEmpty) {
                        _showCustomSnackBar(context, 'Lütfen şifrenizi girin', isError: true);
                        return;
                      }

                      setDialogState(() => isLoading = true);
                      try {
                        final authenticated = await _reauthenticate(context, passwordController.text);
                        if (authenticated) {
                          // Firestore deletion
                          await FirebaseFirestore.instance.collection('users').doc(user.uid).delete();
                          // Auth deletion
                          await user.delete();

                          if (context.mounted) {
                            Navigator.pop(context); // Close dialog
                            _showCustomSnackBar(context, 'Hesabınız başarıyla silindi.');
                            _signOut(context);
                          }
                        }
                      } catch (e) {
                        if (context.mounted) {
                          _showCustomSnackBar(context, 'Hata: $e', isError: true);
                        }
                      } finally {
                        if (context.mounted) setDialogState(() => isLoading = false);
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              child: isLoading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('HESABI SİL'),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _reauthenticate(BuildContext context, String password) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) return false;

    try {
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: password,
      );
      await user.reauthenticateWithCredential(credential);
      return true;
    } catch (e) {
      if (context.mounted) {
        _showCustomSnackBar(context, 'Hatalı şifre. Lütfen tekrar deneyin.', isError: true);
      }
      return false;
    }
  }

  Future<void> _updateProfile(String field, String value) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
        field: value,
        if (field == 'firstName' || field == 'lastName') 'fullName': 'updated', // Placeholder or logic to reconstruct fullName if needed
      });
    }
  }

  void _showEditNameDialog(BuildContext context, String currentFirstName, String currentLastName) {
    final firstController = TextEditingController(text: currentFirstName);
    final lastController = TextEditingController(text: currentLastName);
    final passwordController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.background,
        title: Text('İsim Güncelle', style: TextStyle(color: AppColors.onBackground)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: firstController,
              style: TextStyle(color: AppColors.onBackground),
              decoration: InputDecoration(labelText: 'Ad', labelStyle: TextStyle(color: AppColors.onBackground.withValues(alpha: 0.70))),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: lastController,
              style: TextStyle(color: AppColors.onBackground),
              decoration: InputDecoration(labelText: 'Soyad', labelStyle: TextStyle(color: AppColors.onBackground.withValues(alpha: 0.70))),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: true,
              style: TextStyle(color: AppColors.onBackground),
              decoration: InputDecoration(
                labelText: 'Şifrenizi Girin',
                labelStyle: TextStyle(color: AppColors.onBackground.withValues(alpha: 0.70)),
                hintText: 'Güvenlik için şifre gereklidir',
                hintStyle: TextStyle(color: AppColors.onBackground.withValues(alpha: 0.3)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('İptal', style: const TextStyle(color: AppColors.onBackground)),
          ),
          TextButton(
            onPressed: () async {
              if (firstController.text.trim().isEmpty || lastController.text.trim().isEmpty) {
                _showCustomSnackBar(context, 'Lütfen isim ve soyisim alanlarını doldurun', isError: true);
                return;
              }
              if (passwordController.text.isEmpty) {
                _showCustomSnackBar(context, 'Lütfen güvenliğiniz için şifrenizi girin', isError: true);
                return;
              }
              
              final authenticated = await _reauthenticate(context, passwordController.text);
              if (!authenticated) return;

              final user = FirebaseAuth.instance.currentUser;
              if (user != null) {
                await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
                  'firstName': firstController.text.trim(),
                  'lastName': lastController.text.trim(),
                  'fullName': '${firstController.text.trim()} ${lastController.text.trim()}',
                });
                if (context.mounted) {
                  _showCustomSnackBar(context, 'Profil başarıyla güncellendi');
                  Navigator.pop(context);
                }
              }
            },
            child: Text('Kaydet', style: TextStyle(color: AppColors.onBackground, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showEditPhoneDialog(BuildContext context, String currentPhone) {
    String initialText = currentPhone == 'Belirtilmemiş' ? '' : currentPhone;
    if (initialText.startsWith('+90')) {
      initialText = initialText.substring(3).trim();
    }
    final controller = TextEditingController(text: initialText);
    final passwordController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.background,
        title: Text('Telefon Güncelle', style: TextStyle(color: AppColors.onBackground)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              style: TextStyle(color: AppColors.onBackground),
              decoration: InputDecoration(
                labelText: 'Telefon Numarası',
                hintText: '5xx xxx xx xx',
                prefixText: '+90 ',
                prefixStyle: TextStyle(color: AppColors.onBackground),
                labelStyle: TextStyle(color: AppColors.onBackground.withValues(alpha: 0.70)),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: true,
              style: TextStyle(color: AppColors.onBackground),
              decoration: InputDecoration(
                labelText: 'Şifrenizi Girin',
                labelStyle: TextStyle(color: AppColors.onBackground.withValues(alpha: 0.70)),
                hintText: 'Güvenlik için şifre gereklidir',
                hintStyle: TextStyle(color: AppColors.onBackground.withValues(alpha: 0.3)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('İptal', style: TextStyle(color: AppColors.onBackground.withValues(alpha: 0.7))),
          ),
          TextButton(
            onPressed: () async {
              final phoneDigits = controller.text.trim().replaceAll(RegExp(r'[^0-9]'), '');
              if (phoneDigits.length != 10 || !phoneDigits.startsWith('5')) {
                _showCustomSnackBar(context, 'Lütfen 10 haneli geçerli bir telefon numarası girin (5xx xxx xx xx)', isError: true);
                return;
              }
              if (passwordController.text.isEmpty) {
                _showCustomSnackBar(context, 'Lütfen güvenliğiniz için şifrenizi girin', isError: true);
                return;
              }

              final authenticated = await _reauthenticate(context, passwordController.text);
              if (!authenticated) return;

              final user = FirebaseAuth.instance.currentUser;
              if (user != null) {
                await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
                  'phone': '+90$phoneDigits',
                });
                if (context.mounted) {
                  _showCustomSnackBar(context, 'Telefon numarası başarıyla güncellendi');
                  Navigator.pop(context);
                }
              }
            },
            child: Text('Kaydet', style: TextStyle(color: AppColors.onBackground, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'Hesabım',
          style: TextStyle(color: AppColors.onBackground, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          Consumer<NotificationProvider>(
            builder: (context, notificationProvider, _) {
              final unreadCount = notificationProvider.unreadCount;
              return IconButton(
                icon: Stack(
                  children: [
                    const Icon(Icons.notifications_none, color: AppColors.onBackground, size: 28),
                    if (unreadCount > 0)
                      Positioned(
                        right: 2,
                        top: 2,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                          constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
                          child: Text(
                            unreadCount > 9 ? '9+' : unreadCount.toString(),
                            style: TextStyle(color: AppColors.onBackground, fontSize: 8, fontWeight: FontWeight.bold),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsPage())),
              );
            },
          ),
        ],
      ),
      body: user == null
          ? const Center(child: Text('Giriş yapılmadı'))
          : StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Center(child: Text('Bir hata oluştu'));
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

                final userData = snapshot.data?.data() as Map<String, dynamic>?;
                final firstName = userData?['firstName'] ?? '';
                final lastName = userData?['lastName'] ?? '';
                final name = (firstName.isEmpty && lastName.isEmpty) 
                    ? (userData?['name'] ?? 'Kullanıcı') 
                    : '$firstName $lastName';
                final phone = userData?['phone'] ?? 'Belirtilmemiş';
                final role = userData?['role'] ?? 'user';

                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                  child: Column(
                    children: [
                      _buildInfoCard(
                        'Kişisel Bilgiler', 
                        name, 
                        Icons.edit_outlined, 
                        onTap: () => _showEditNameDialog(context, firstName, lastName),
                      ),
                      const SizedBox(height: 12),
                      _buildInfoCard(
                        'Telefon Numarası', 
                        phone, 
                        Icons.edit_outlined, 
                        onTap: () => _showEditPhoneDialog(context, phone),
                      ),
                      const SizedBox(height: 12),
                      _buildInfoCard(
                        'Puanlarım', 
                        '${userData?['points'] ?? 0} Puan', 
                        Icons.auto_awesome_outlined, 
                        onTap: () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const LoyaltyPage()));
                        },
                      ),
                      const SizedBox(height: 16),
                      

                      // Navigation Menu
                      _buildMenuCard(context, Icons.share_outlined, 'Arkadaşına Öner', () async {
                        try {
                          const shareMessage = 'Yeva Coffee uygulamasını indirdin mi? Harika kahveler seni bekliyor! \n\nUygulamayı indir: https://yevacoffee.com/download';
                          await Share.share(shareMessage);
                        } catch (e) {
                          if (context.mounted) {
                            _showCustomSnackBar(context, 'Paylaşım yapılamadı: $e', isError: true);
                          }
                        }
                      }),
                      _buildMenuCard(context, Icons.favorite_border, 'Favorilerim', () {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const FavoritesPage()));
                      }),
                      _buildMenuCard(context, Icons.shopping_bag_outlined, 'Önceki Siparişlerim', () {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const MyOrdersPage()));
                      }),
                      _buildMenuCard(context, Icons.confirmation_number_outlined, 'Çekiliş Biletlerim', () {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const MyTicketsPage()));
                      }),
                      _buildMenuCard(context, Icons.help_outline, 'Yardım Merkezi', () {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpCenterPage()));
                      }),
                      _buildMenuCard(context, Icons.no_food_outlined, 'Alerjen Listesi', () {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const AllergensPage()));
                      }),
                      _buildMenuCard(context, Icons.storefront_outlined, 'Şubeler', () {}, isComingSoon: true),
                      _buildMenuCard(context, Icons.language_outlined, 'Dil Seçimi', () {}, isComingSoon: true),
                      
                      if (role == 'admin' || role == 'manager')
                        _buildMenuCard(context, Icons.admin_panel_settings_outlined, 'Yönetim Paneli', () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboard()));
                        }),

                      if (role == 'staff')
                        _buildMenuCard(context, Icons.restaurant_menu_outlined, 'Garson Paneli', () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const LiveOrdersPage()));
                        }),

                      _buildMenuCard(context, Icons.logout, 'Çıkış Yap', () => _signOut(context)),

                      const SizedBox(height: 12),
                      _buildMenuCard(
                        context, 
                        Icons.delete_forever_outlined, 
                        'Hesabımı Sil', 
                        () => _deleteAccount(context),
                      ),

                      const SizedBox(height: 24),
                      Text(
                        'Uygulama Versiyonu',
                        style: TextStyle(color: AppColors.onBackground.withValues(alpha: 0.5), fontSize: 12),
                      ),
                      Text(
                        '1.0.0 (1)',
                        style: TextStyle(color: AppColors.onBackground.withValues(alpha: 0.4), fontSize: 12),
                      ),
                      const SizedBox(height: 40),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _buildInfoCard(String label, String value, IconData icon, {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.onSurface)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.onBackground.withValues(alpha: 0.1)),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 20, color: AppColors.onSurface),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildMenuCard(BuildContext context, IconData icon, String title, VoidCallback onTap, {bool isComingSoon = false}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isComingSoon ? AppColors.cardBg.withValues(alpha: 0.5) : AppColors.cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: Icon(icon, color: Colors.grey.shade700, size: 22),
        title: Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: isComingSoon ? AppColors.onSurface.withValues(alpha: 0.5) : AppColors.onSurface)),
        trailing: isComingSoon
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.onBackground.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Yakında',
                  style: TextStyle(fontSize: 10, color: AppColors.onBackground.withValues(alpha: 0.7), fontWeight: FontWeight.bold),
                ),
              )
            : const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
        onTap: isComingSoon ? null : onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
