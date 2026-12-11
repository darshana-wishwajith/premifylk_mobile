import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../widgets/ui.dart';

void openProduct(BuildContext context, Product p) => context.push('/product/${p.id}');

/// Icon for a category name (falls back to a tag).
IconData categoryIcon(String name) {
  final n = name.toLowerCase();
  if (n.contains('stream') || n.contains('tv') || n.contains('movie')) return L.tv;
  if (n.contains('ai') || n.contains('gpt')) return L.sparkles;
  if (n.contains('design') || n.contains('creative')) return L.penLine;
  if (n.contains('edit') || n.contains('video')) return L.film;
  if (n.contains('music') || n.contains('audio')) return L.music;
  if (n.contains('vpn') || n.contains('security')) return L.shieldCheck;
  if (n.contains('educat') || n.contains('learn') || n.contains('course')) return L.bookOpen;
  if (n.contains('soft') || n.contains('office') || n.contains('product') || n.contains('util')) return L.layers;
  return L.tag;
}

String categoryBlurb(Category c) {
  if (c.description.isNotEmpty) return c.description;
  final n = c.name.toLowerCase();
  if (n.contains('stream')) return 'Movies, series and live sport on every screen.';
  if (n.contains('ai')) return 'Write, research and create faster with AI.';
  if (n.contains('design')) return 'Pro design tools for creators and teams.';
  if (n.contains('edit')) return 'Edit video and photos like a pro.';
  if (n.contains('music')) return 'Ad-free music and podcasts.';
  if (n.contains('vpn')) return 'Private, secure browsing anywhere.';
  if (n.contains('educat')) return 'Courses and learning platforms.';
  if (n.contains('soft')) return 'Office and productivity suites.';
  return 'Premium ${c.name.toLowerCase()} subscriptions at Sri Lankan prices.';
}

enum SortBy { popular, priceLow, priceHigh, newest }

extension SortByText on SortBy {
  String get label => const {SortBy.popular: 'Popular', SortBy.priceLow: 'Price: low to high', SortBy.priceHigh: 'Price: high to low', SortBy.newest: 'Newest'}[this]!;
}

List<Product> sortProducts(List<Product> list, SortBy by) {
  final r = [...list];
  switch (by) {
    case SortBy.popular:
      r.sort((a, b) => b.reviewCount.compareTo(a.reviewCount));
    case SortBy.priceLow:
      r.sort((a, b) => a.minPrice.compareTo(b.minPrice));
    case SortBy.priceHigh:
      r.sort((a, b) => b.minPrice.compareTo(a.minPrice));
    case SortBy.newest:
      r.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }
  return r;
}

bool matches(Product p, String q) => q.isEmpty || '${p.name} ${p.category}'.toLowerCase().contains(q.toLowerCase());

/// Weekend deals end Monday 00:00 Sri Lanka time.
DateTime dealEnd() {
  final lk = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
  final daysToMonday = (DateTime.monday - lk.weekday + 7) % 7;
  final mondayLk = DateTime.utc(lk.year, lk.month, lk.day).add(Duration(days: daysToMonday == 0 ? 7 : daysToMonday));
  return mondayLk.subtract(const Duration(hours: 5, minutes: 30));
}

/// A deal is a longer plan that's cheaper than paying monthly.
class Deal {
  Deal(this.product, this.planIndex, this.percent, this.price, this.oldPrice);
  final Product product;
  final int planIndex, percent;
  final num price, oldPrice;
}

List<Deal> dealsFrom(List<Product> products) {
  final out = <Deal>[];
  for (final p in products) {
    var best = -1, pct = 0;
    for (var i = 1; i < p.plans.length; i++) {
      final s = int.tryParse(RegExp(r'\d+').firstMatch(p.saveLabel(i))?.group(0) ?? '') ?? 0;
      if (s > pct) (best, pct) = (i, s);
    }
    if (best > 0) {
      final base = p.plans.first;
      out.add(Deal(p, best, pct, p.plans[best].price, base.price / base.months * p.plans[best].months));
    }
  }
  out.sort((a, b) {
    if (a.product.inStock != b.product.inStock) return a.product.inStock ? -1 : 1;
    return b.percent.compareTo(a.percent);
  });
  return out;
}
