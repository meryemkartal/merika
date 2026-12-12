import 'package:flutter/material.dart';

class SinavSecimSayfasi extends StatelessWidget {
  const SinavSecimSayfasi({super.key, required this.onSec});

  final void Function(String sinav) onSec;

  Future<void> _yksSec(BuildContext context) async {
    final oturum = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
              child: Text(
                'Hangi oturumlara hazırlanıyorsun?',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.looks_one_outlined),
              title: const Text('Sadece TYT'),
              subtitle: const Text('Temel Yeterlilik Testi'),
              onTap: () => Navigator.pop(ctx, 'tyt'),
            ),
            ListTile(
              leading: const Icon(Icons.looks_two_outlined),
              title: const Text('TYT + AYT'),
              subtitle: const Text('AYT alanını bir sonraki adımda seçeceksin'),
              onTap: () => Navigator.pop(ctx, 'ayt'),
            ),
            ListTile(
              leading: const Icon(Icons.translate),
              title: const Text('TYT + YDT'),
              subtitle: const Text('Yabancı dil testi; dili bir sonraki adımda seçeceksin'),
              onTap: () => Navigator.pop(ctx, 'ydt'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!context.mounted || oturum == null) return;

    if (oturum == 'tyt') {
      onSec('YKS TYT');
      return;
    }

    if (oturum == 'ydt') {
      const diller = [
        ('İngilizce', Icons.language),
        ('Almanca', Icons.language),
        ('Fransızca', Icons.language),
        ('Arapça', Icons.language),
        ('Rusça', Icons.language),
      ];
      final dil = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                child: Text(
                  'YDT dilini seç',
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
              ),
              for (final d in diller)
                ListTile(
                  leading: Icon(d.$2),
                  title: Text(d.$1),
                  onTap: () => Navigator.pop(ctx, d.$1),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
      if (!context.mounted || dil == null) return;
      onSec('YKS TYT+YDT $dil');
      return;
    }

    final dal = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
              child: Text(
                'AYT alanını seç',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.calculate),
              title: const Text('Sayısal'),
              subtitle: const Text('Matematik, Fizik, Kimya, Biyoloji'),
              onTap: () => Navigator.pop(ctx, 'SAY'),
            ),
            ListTile(
              leading: const Icon(Icons.balance),
              title: const Text('Eşit Ağırlık'),
              subtitle: const Text('Matematik, Edebiyat, Tarih-1, Coğrafya-1'),
              onTap: () => Navigator.pop(ctx, 'EA'),
            ),
            ListTile(
              leading: const Icon(Icons.menu_book),
              title: const Text('Sözel'),
              subtitle: const Text('Edebiyat, Tarih, Coğrafya, Felsefe, Din'),
              onTap: () => Navigator.pop(ctx, 'SÖZ'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!context.mounted || dal == null) return;
    onSec('YKS TYT+AYT $dal');
  }

  Future<void> _oabtSec(BuildContext context) async {
    const alanlar = [
      ('Sınıf Öğretmenliği', 'ÖABT Sınıf Öğretmenliği', Icons.child_care),
      ('Okul Öncesi Öğretmenliği', 'ÖABT Okul Öncesi', Icons.toys),
      ('Türkçe Öğretmenliği', 'ÖABT Türkçe', Icons.translate),
      ('İlköğretim Matematik Öğretmenliği', 'ÖABT İlköğretim Matematik', Icons.calculate),
      ('Fen Bilimleri Öğretmenliği', 'ÖABT Fen Bilimleri', Icons.science),
      ('Sosyal Bilgiler Öğretmenliği', 'ÖABT Sosyal Bilgiler', Icons.public),
      ('Türk Dili ve Edebiyatı Öğretmenliği', 'ÖABT Türk Dili ve Edebiyatı', Icons.auto_stories),
      ('Tarih Öğretmenliği', 'ÖABT Tarih', Icons.history_edu),
      ('Coğrafya Öğretmenliği', 'ÖABT Coğrafya', Icons.map),
      ('Matematik Öğretmenliği (Lise)', 'ÖABT Matematik', Icons.functions),
      ('Fizik Öğretmenliği', 'ÖABT Fizik', Icons.bolt),
      ('Kimya / Kimya Teknolojisi Öğretmenliği', 'ÖABT Kimya', Icons.biotech),
      ('Biyoloji Öğretmenliği', 'ÖABT Biyoloji', Icons.eco),
      ('Din Kültürü ve Ahlak Bilgisi / İHL Meslek Dersleri', 'ÖABT Din Kültürü', Icons.menu_book),
      ('Rehberlik', 'ÖABT Rehberlik', Icons.psychology_alt),
      ('Beden Eğitimi Öğretmenliği', 'ÖABT Beden Eğitimi', Icons.sports_soccer),
      ('Özel Eğitim Öğretmenliği', 'ÖABT Özel Eğitim', Icons.volunteer_activism),
    ];
    final secilen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
              child: Text(
                'Hangi alanda öğretmen olacaksın?',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'AGS konuları da otomatik eklenir.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ),
            for (final a in alanlar)
              ListTile(
                leading: Icon(a.$3),
                title: Text(a.$1),
                onTap: () => Navigator.pop(ctx, a.$2),
              ),
            const SizedBox(height: 8),
          ],
          ),
        ),
      ),
    );
    if (!context.mounted || secilen == null) return;
    onSec(secilen);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 32),
            Text('Merika', style: Theme.of(context).textTheme.displaySmall),
            const SizedBox(height: 8),
            Text(
              'Hangi sınava hazırlanıyorsun?',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 32),
            _SinavKarti(
              baslik: 'KPSS Lisans',
              aciklama: 'Genel Yetenek - Genel Kültür',
              ikon: Icons.account_balance,
              onTap: () => onSec('KPSS Lisans'),
            ),
            const SizedBox(height: 12),
            _SinavKarti(
              baslik: 'KPSS Önlisans',
              aciklama: 'Genel Yetenek - Genel Kültür',
              ikon: Icons.account_balance,
              onTap: () => onSec('KPSS Önlisans'),
            ),
            const SizedBox(height: 12),
            _SinavKarti(
              baslik: 'KPSS Ortaöğretim',
              aciklama: 'Genel Yetenek - Genel Kültür',
              ikon: Icons.account_balance,
              onTap: () => onSec('KPSS Ortaöğretim'),
            ),
            const SizedBox(height: 12),
            _SinavKarti(
              baslik: 'AGS',
              aciklama: 'Öğretmen adayları için Akademi Giriş Sınavı',
              ikon: Icons.school,
              onTap: () => onSec('AGS'),
            ),
            const SizedBox(height: 12),
            _SinavKarti(
              baslik: 'ÖABT',
              aciklama: 'Öğretmenlik Alan Bilgisi Testi (AGS ile birlikte)',
              ikon: Icons.cast_for_education,
              onTap: () => _oabtSec(context),
            ),
            const SizedBox(height: 12),
            _SinavKarti(
              baslik: 'ALES',
              aciklama: 'Sayısal ve Sözel',
              ikon: Icons.psychology,
              onTap: () => onSec('ALES'),
            ),
            const SizedBox(height: 12),
            _SinavKarti(
              baslik: 'YKS',
              aciklama: 'TYT ve AYT (Sayısal, Eşit Ağırlık, Sözel)',
              ikon: Icons.menu_book,
              onTap: () => _yksSec(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _SinavKarti extends StatelessWidget {
  const _SinavKarti({
    required this.baslik,
    required this.aciklama,
    required this.ikon,
    required this.onTap,
  });

  final String baslik;
  final String aciklama;
  final IconData ikon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(ikon, size: 40),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(baslik, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(aciklama),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}