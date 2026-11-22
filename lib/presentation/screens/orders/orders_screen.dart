import 'package:flutter/material.dart';

import '../../../core/design/widgets/mir_widgets.dart';

/// Pesanan dari toko online (POS-09).
///
/// Belum ada sumber data: checkout toko online dan endpoint pesanan untuk kasir belum tersedia
/// di server, jadi layar ini jujur menampilkan keadaan kosong (tanpa data contoh).
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final pad = MirLayout.hPadding(MediaQuery.sizeOf(context).width);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(pad.left, MirSpace.s8, pad.right, 0),
              child: const MirGreetingHeader(caption: 'Dari toko online', title: 'Pesanan online'),
            ),
            const Expanded(
              child: MirEmptyState(
                icon: Icons.local_shipping_outlined,
                title: 'Belum ada pesanan',
                message: 'Pesanan dari toko online akan muncul di sini setelah fitur pesanan tersambung ke server.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
